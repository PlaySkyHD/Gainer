# Design

## Kontext

Der manuelle Export existiert für beide Arten: `HealthReviewCoordinator.exportWorkout` (Krafttraining, `HKWorkout` `.other`, Identifier `gainer.health.workout.v1.<sha256>`, Version = `serverVersion`) und `CardioHealthExporter.export` (Cardio mit Puls, Distanz, Energie, Identifier `gainer.cardio.v1.<sha256>`). Beide führen ein Ledger in den Sync-Metadaten des Kontos (`health-ledger:workout-export:<id>`, `health-ledger:cardio-export:<id>`). Nativ ersetzt dieselbe Kennung mit höherer Version, gleiche oder niedrigere ergibt `alreadyPresent`.

## Entscheidungen

### Ein Auto-Exporter für beide Arten

`HealthWorkoutAutoExporter` (`lib/data/repositories/health/`) nutzt die bestehenden Export-Pfade und entscheidet anhand von Aggregaten und Ledger, was zu tun ist. Ein Lauf liest je Art alle Aggregate und alle Ledger-Einträge (neu: `LocalSyncStore.readSyncMetadataByPrefix`) und rechnet im Speicher, statt je Einheit einzeln abzufragen.

- Export-Kandidaten: nicht gelöscht, abgeschlossen, Ende in den letzten 35 Tagen (wie der Aktivitätsimport). Krafttraining nur serverbestätigt und nicht lokal gelöscht; Cardio nicht aus Health importiert.
- Löschkandidaten: Ledger mit Sync-Identifier und Status `saved`, `alreadyPresent` oder `deleteFailed` und ein Beleg für die Löschung: `deletedAtUtc` im Arbeitsstand oder Server-Snapshot, ein Sync-Tombstone (`LocalSyncStore.hasTombstone`; der Pull entfernt vom Server gelöschte Aggregate ganz) oder ein Cardio-Export, der vor der Serverbestätigung lief (`serverConfirmed: false` im Ledger) und dessen Aggregat fehlt: Angelegt und vor dem Senden gelöscht, entfernt der Store die Ressource ohne Spur. Sieht ein Lauf die Einheit später serverbestätigt, setzt er `serverConfirmed` auf `true`. Ein sonst fehlendes Aggregat löst keine Löschung aus, damit ein unvollständiger lokaler Stand (Schema-Reset vor dem nächsten Pull) nichts in Health entfernt.
- Ein Lauf zur Zeit. Ein Auslöser während eines Laufs merkt einen Folgelauf vor, damit eine gerade eingetroffene Serverbestätigung nicht verloren geht. Der Lauf wirft nie.

Auslöser: Start nach dem ersten Sync-Versuch, Rückkehr in die App (`AppLifecycleListener`), jeder Sync mit gepushten oder gezogenen Änderungen (`AccountScope._synchronizeAndRefresh`), jede lokale Cardio-Änderung (`CardioRepository.changes`) und das Beenden eines Trainings oder einer Cardio-Einheit.

### Versionen bei Änderungen

Krafttraining: neu exportieren, wenn die Server-Version höher ist als die im Ledger. Server-Versionen steigen monoton.

Cardio: Die lokale optimistische Version kann der späteren Server-Version vorauslaufen (zusammengefasste Mutationen), eine reine Versionsprüfung verpasste dann Änderungen. Das Ledger speichert deshalb einen SHA-256 der exportierten Inhalte (Sportart, Zeiten, Intervall, Puls, Distanz, Energie). Weicht er ab, exportiert der Exporter mit `max(aktuelle Version, Ledger-Version + 1)`, sodass HealthKit ersetzt. Ledger-Einträge ohne Hash (vor diesem Change) vergleichen die Version wie bisher. Notizen oder Zone ändern nichts in Health und lösen keinen Export aus.

Beim Ersetzen tauscht HealthKit nur das Workout aus; zugeordnete Puls-, Distanz- und Energieproben der alten Version blieben stehen und zählten doppelt. Neue Cardio-Proben tragen deshalb Gainers eigenen Metadaten-Schlüssel (`GainerCardioSyncIdentifier` mit der Kennung der Einheit, `GainerCardioSyncVersion` mit der Exportversion; bewusst nicht `HKMetadataKeySyncIdentifier`, das Proben gegenseitig ersetzte). Jeder Aufruf von `exportCardioSession`, auch der mit `alreadyPresent`, löscht Gainers Proben dieser Kennung mit einer anderen Version als der des gültigen Workouts (niedriger: ersetzt, höher: abgebrochener Versuch); das Prädikat verlangt den eigenen Schlüssel und Gainer als Quelle. Altbestand ohne Schlüssel hängt nur am alten Workout und wäre nach dem Ersetzen nicht mehr auffindbar; er wird vor dem Schreiben gelöscht. Scheitert das Abfragen oder Löschen vor dem Schreiben, bricht der Export ab, bevor er etwas schreibt; scheitert das Aufräumen nach dem Speichern, wirft der Aufruf trotzdem. Dart vermerkt dann `lastAttemptFailed`, und `needsExport` liefert dafür auch bei gleichen Inhalten `true`, sodass der nächste automatische Lauf über den `alreadyPresent`-Zweig aufräumt. Die Detailansicht zeigt die Einheit bis dahin nicht als gesichert. Weil ein gescheiterter Aufruf Workout und Proben schon gespeichert haben kann, vermerkt das Fehler-Ledger die Kennung (Dart leitet sie wie `stableCardioSyncIdentifier` ab) sowie versuchte Version und Inhalts-Hash. Ein `failed`-Eintrag mit Kennung gilt beim Löschen als Kandidat, und `deleteExportedWorkout` löscht für Cardio-Kennungen zusätzlich alle Gainer-Proben der Einheit, auch ohne gefundenes Workout; ein Fehler bleibt als `deleteFailed` wiederholbar. Weichen die Inhalte vom versuchten Hash ab, exportiert der nächste Versuch mindestens mit versuchter Version + 1, sonst meldete HealthKit eine zurückgenommene Änderung als „schon vorhanden“.

### Löschen in Apple Health

Neue Pigeon-Methode `deleteExportedWorkout(syncIdentifier) -> bool`. Swift prüft das Format (`gainer.health.workout.v1.` bzw. `gainer.cardio.v1.` plus 64 Hex-Zeichen), sucht Workouts per `HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, …)`, sammelt deren zugeordnete Proben (`HKQuery.predicateForObjects(from: workout)`) der Typen mit Schreibrecht und löscht alles mit `HKHealthStore.delete(_:)`. HealthKit lässt eine App nur eigene Objekte löschen; mit Teilen-Recht sieht die App ihre eigenen Proben auch ohne Leserecht. Ohne Treffer liefert die Methode `false` (vom Nutzer schon in Health gelöscht) – das Ledger gilt dann ebenfalls als `deleted`.

### Berechtigung

Neue Pigeon-Methode `workoutWriteAccess()` liefert für den Workout-Typ `notDetermined`, `denied` oder `authorized` (`HKHealthStore.authorizationStatus(for:)`, fragt nie). Automatische Läufe exportieren nur bei `authorized` und fragen nie. Nach dem Beenden einer Einheit fragt Gainer mit dem Cardio-Dialog (Workout, Puls, Distanz, Energie), damit ein einziger Systemdialog beide Arten abdeckt, sobald einer dieser Typen unbestimmt ist. Das meldet die Pigeon-Methode `workoutSyncAuthorizationPending()` über `HKHealthStore.statusForAuthorizationRequest(toShare:read:)` (`.shouldRequest`), ohne Dialog. Ein schon über den manuellen Krafttraining-Export erlaubter Workout-Typ reicht deshalb nicht: Sonst sicherte die Automatik Cardio-Einheiten ohne Puls, vermerkte sie als gesichert und fragte nie wieder. Solange die Methode `true` meldet, überspringen automatische Läufe Cardio (Krafttraining läuft weiter): Der Controller speichert die Einheit vor `afterUserFinished`, und das Änderungssignal startet sofort einen Lauf, der sie sonst noch vor dem Dialog ohne Puls sicherte. Der Lauf nach dem Dialog holt sie nach. Bei verweigertem Workout fragt Gainer nicht nach den Proben. Danach sind alle Typen entschieden; es gibt keine zweite Anfrage. Mehr → Apple Health liest den Workout-Zugriff ohne Dialog (auch nach der Rückkehr aus den iOS-Einstellungen) und erklärt bei `denied` den Weg über Health → Datenzugriff & Geräte → Gainer; die einmalige Nachfrage kündigt es nur bei `notDetermined` an.

### Schalter

`InstallationHealthWorkoutAutoExportSetting` speichert `health-workout-auto-export` in den Installations-Metadaten (wie der Merker des Aktivitätsimports): HealthKit-Rechte gehören zur App, nicht zum Konto. Fehlt der Eintrag, ist der Schalter an. Der Bildschirm zeigt ihn in einem eigenen Abschnitt „Trainings sichern“; der Rest des Bildschirms bleibt unverändert, damit der parallele Gewichtsimport-Change (#786) konfliktarm dazukommt.

## Risiken

- Dauerhaft scheiternde Exporte (z. B. länger als 24 h) werden bei jedem Lauf erneut versucht. Der Lauf ist billig und läuft nur bei Änderungen, Start und Rückkehr.
- Swift lässt sich unter Linux nicht bauen; Typen und Build belegt erst die CI.
