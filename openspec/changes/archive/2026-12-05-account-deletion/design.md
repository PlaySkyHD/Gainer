# Design

## Kontext

Das Design ist im Issue #637 mit dem Nutzer festgelegt (Refinement 2026-12-05). Hier stehen nur die Entscheidungen, die das Issue der Implementierung überlässt.

## Entscheidungen

### D1 Löschreihenfolge als typisierte Schrittliste

`AccountDeletionService` hält eine geordnete Liste von Schritten `Step<T>(x => x.UserId)`. Jeder Schritt löscht per `ExecuteDeleteAsync` mit `IgnoreQueryFilters` alle Zeilen des Kontos in einer Tabelle. Die Reihenfolge folgt den `Restrict`-Fremdschlüsseln: Sync-Zustand, Übergaben, Änderungs-Feed, verarbeitete Mutationen, Sync-Clients; dann Trainingsdaten (Sätze, Mobility-Einträge, Übungen im Training, Trainings, Rhythmus, Planeinträge, Pläne, eigene Übungen), Ernährung, Körperdaten, Profil, Gedächtnis, KI-Zustimmung, Strava; dann Sitzungen, Einladung, Identity-Zeilen (Claims, Logins, Passkeys, Rollen, Tokens) und zuletzt der Nutzer. `Workout.SourceWorkoutId` verweist per `Restrict` auf Trainings desselben Kontos; der Dienst setzt die Verweise vor dem Löschen auf `null`, weil Postgres `RESTRICT` sofort prüft. Die Typen der Schrittliste sind die Quelle für den Wächtertest.

Verworfen: nur den Identity-Nutzer löschen und auf Kaskaden vertrauen. Die `Restrict`-Beziehungen zwischen Tabellen desselben Kontos können dabei je nach Reihenfolge der Kaskade scheitern, und eine neue Tabelle fiele nicht auf.

### D2 Marker gelöschter Sitzungen in eigener Tabelle

`device_sessions` hat einen Fremdschlüssel auf den Nutzer. Statt ihn zu lösen, kopiert der Dienst die App-Sitzungen des Kontos vor dem Löschen in `identity.deleted_account_sessions` (Sitzungs-ID, aktueller und vorheriger Token-Hash, Konto-GUID, Zeitpunkt; kein Gerätename). Connector-Sitzungen bekommen keinen Marker, weil Assistenten keine lokale Kopie halten. Der Refresh sucht zuerst die normale Sitzung und, wenn es keine gibt, einen Marker mit passendem Token-Hash.

### D3 Signal für deaktivierte Konten aus dem Kontostand

`RefreshAsync` liefert für eine App-Sitzung eines deaktivierten Kontos (bestätigt, nicht aktiv) `AccountDeactivated`, solange der Widerruf weniger als 90 Tage zurückliegt. Der Grund stammt aus dem Kontostand der gefundenen Sitzung, nie aus dem Request. Nach einer Reaktivierung ist das Konto aktiv; die widerrufene Sitzung liefert dann wie bisher `invalid_refresh_token`. Connector-Refreshs liefern weiter nur `Invalid`.

### D4 Bereinigung nach 90 Tagen

`AccountSignalCleanupWorker` (Hosted Service) entfernt einmal täglich, erstmals fünf Minuten nach dem Start, Marker älter als 90 Tage und widerrufene Sitzungen mit Widerruf älter als 90 Tage. Zusätzlich läuft dieselbe Bereinigung beim Deaktivieren und beim Löschen in deren Transaktion. So bleibt kein Rest länger als 90 Tage und einen Tag, auch wenn lange niemand ein Konto deaktiviert oder löscht. Unabhängig davon prüft der Refresh die 90 Tage selbst, damit das Ergebnis nicht vom Zeitpunkt der Bereinigung abhängt. Ein Fehler eines Laufs wird protokolliert, der nächste Lauf versucht es erneut.

Verworfen: nur beim Deaktivieren und Löschen bereinigen (Review-Befund: Reste blieben bei seltenen Admin-Aktionen unbegrenzt und widersprächen der Datenschutzseite).

### D5 Strava ohne Nutzerkontext

Die Abmeldung liest die Strava-Verbindung des Kontos mit `IgnoreQueryFilters` und nutzt `StravaTokenVault` und `IStravaApiClient` direkt, weil der Nutzerkontext des Requests der Betreiber ist. Fehler (`StravaApiException`, Timeout) werden ohne Token als Information protokolliert; die Löschung läuft weiter.

### D6 Nebenläufigkeit

Vor der Transaktion prüft der Dienst Existenz und Status, damit ein abgelehntes Konto keine Strava-Abmeldung auslöst. In der Transaktion sperrt er die Admin-Rollenzeile wie `AccountStatusService` und prüft erneut. Wird das Konto dazwischen reaktiviert, lehnt er ab; Strava ist dann bereits abgemeldet, was die Person selbst wieder verbinden kann.

### D7 App

Der API-Client reicht den `code` eines abgelehnten Refresh an den Controller weiter. `account_deleted` schließt das Konto, löscht die lokale Datenbank dieses Kontos und den Checkpoint. `account_deactivated` schließt das Konto, behält den Checkpoint und zeigt die Anmeldung mit „Dieses Konto ist gesperrt.“; beim nächsten Start versucht `restore` den Refresh erneut. Ein Merker `locked-account-id` in der Installationsdatenbank verhindert, dass ein Start ohne Netz das gesperrte Konto offline öffnet; die nächste Online-Öffnung eines Kontos oder die Löschung entfernt ihn. Bei `account_deleted` setzt die App diesen Merker vor dem Löschen der Datei `accounts/account-<id>.sqlite` (Pfad aus demselben Helfer wie beim Öffnen). Scheitert das Löschen, bleibt der Checkpoint, damit der nächste Start erneut löscht, ein Start ohne Netz öffnet das Konto wegen des Merkers nicht, und der Hinweis lautet nur „Dieses Konto wurde gelöscht.“ Hat ein anderer Admin das Konto schon gelöscht (404), entfernt die Kontoverwaltung die Zeile wie nach Erfolg. Meldet sich auf dem Gerät ein anderes Konto an, ersetzt dessen Checkpoint den gesperrten; das Signal erreicht dieses Gerät dann nicht mehr. Das Runbook nennt diese Grenze zusammen mit der 90-Tage-Grenze.

## Risiken

- Ein Gerät, das länger als 90 Tage offline war oder auf dem inzwischen ein anderes Konto angemeldet ist, behält die lokale Kopie, bis die App entfernt wird. Dasselbe gilt, wenn zwischen Deaktivieren und Löschen mehr als 90 Tage liegen; das Runbook verlangt deshalb, zeitnah nach dem Deaktivieren zu löschen.
- Eine Wiederherstellung aus einem Backup bringt gelöschte Konten zurück; das Runbook verlangt, die Löschungen seit dem Snapshot erneut auszuführen.
