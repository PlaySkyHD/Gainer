# Design

## Kontext

Der Sync kennt ein Schreibgerät je Konto. Die App speichert jede Änderung atomar mit einem Outbox-Eintrag und sendet sie später mit Basisversion. Der Server prüft die Basisversion in jedem Handler und schreibt jede angenommene Änderung als Batch in den Änderungsfeed (`ChangeBatch` mit `MutationId`, `ChangeItem` mit Version und Snapshot). Die App erkennt eigene Batches an `originMutationId` und behandelt alle anderen als fremd.

Zwei Stellen in der App setzen voraus, dass es keinen zweiten Schreiber gibt:

1. **Senden:** `_rebaseOnServerVersion` (`sync_repository.dart`) sendet den lokalen Stand erneut auf die vom Server genannte Version, sobald sie neuer ist als die gezogene. Gedacht ist das für eine verlorene Antwort. Hat inzwischen ein anderer geschrieben, überschreibt die App dessen Änderung still.
2. **Ziehen:** `_applyUpsert` behält bei wartenden Einträgen den lokalen Arbeitsstand und legt für eine fremde Version über der Basis einen Konflikt an (`_conflictOnForeignChange`). „Serverstand nutzen“ verwirft dann die lokale Änderung, „Lokalen Stand erzwingen“ die fremde.

Es gibt bereits einen serverseitigen Schreiber: `ExerciseMuscleCorrector` sperrt den Sync-Zustand, ruft den Handler mit `ChangeCollector` auf und hängt einen Batch ohne Ursprungsmutation an. Die Schreib-Tools folgen diesem Muster.

## Ziele

- Der Assistent kann über MCP alles schreiben, was die App in Ernährung, Wasser, Körper und Strava erfasst. Training und Übungen folgen im nächsten Change mit denselben Bausteinen.
- Keine Änderung geht still verloren, weder auf dem Telefon noch vom Assistenten.
- Konflikte entstehen nur, wenn beide Seiten dasselbe Feld oder denselben Eintrag verschieden geändert haben.
- Schreiben braucht eine eigene, ausdrückliche Freigabe; Ändern und Löschen eine Bestätigung des Nutzers.

## Nicht-Ziele

- Cardio, Coach, laufende Trainings, Kontoverwaltung und Gerätewechsel über MCP.
- Werte, die nur auf dem Telefon liegen (Wasserziel, Pulszonen).
- Echte Mehrgeräte-Bearbeitung: Es bleibt ein Schreibgerät; der Server ist der einzige zusätzliche Schreiber.

## Entscheidungen

### Git als Vorbild: Fast-Forward beim Senden, Merge beim Ziehen

Git erlaubt jedem Klon zu schreiben, nimmt einen Push aber nur als Fast-Forward an und führt fremde Stände beim Client mit drei Ständen zusammen (gemeinsamer Vorfahr, eigener, fremder Stand). Gainer übernimmt beides:

- **Fast-Forward (Server).** `SyncMutationProcessor.StaleBaseVersionAsync` nennt die aktuelle Version nur, wenn jede Version der Ressource über der Basis des Eintrags aus einem Batch stammt, dessen `MutationId` in `ProcessedMutations` mit derselben `ClientId` steht. Batches ohne `MutationId` (Assistent, Muskelkorrektur) oder von anderen Geräten gelten als fremd; dann antwortet der Server `stale_base_version` ohne Version. Die App kann so nicht mehr darüber senden, und ihr Eintrag wartet als Konflikt auf den Pull. Der Fall der verlorenen Antwort bleibt unverändert, weil dort die neuere Version vom selben Gerät stammt. Das schützt auch Apps mit Protokoll 5.
- **Merge (App, Protokoll 6).** Zieht die App eine fremde Änderung einer Ressource mit wartenden Einträgen, führt sie in `_applyUpsert` drei Stände zusammen, bevor sie den Serverstand ersetzt:
  - Basis: `serverSnapshot` des Umschlags, nur wenn `serverVersion` der Basisversion des ersten wartenden Eintrags entspricht.
  - Eigener Stand: `workingCopy`.
  - Fremder Stand: der gezogene Snapshot.

  Gelingt der Merge, wird der Arbeitsstand der zusammengeführte Stand. Die wartenden Einträge und ein Konflikt `stale_base_version` dieser Ressource werden durch genau einen wartenden Eintrag mit dem zusammengeführten Stand und der gezogenen Version als Basis ersetzt („ein wartender Stand je Ressource“). Der Lauf sendet in einer zweiten Runde. Gelingt er nicht, bleibt das heutige Verhalten: sichtbarer Konflikt.

Alternative „Eingang mit Aufträgen, die das Telefon ausführt“: hält das Einzelschreiber-Modell wörtlich ein, braucht aber einen neuen Ressourcentyp, und Einträge erscheinen erst nach dem nächsten App-Start. Verworfen zugunsten sofort sichtbarer Daten; die Entscheidung traf der Nutzer.

### Regeln des Drei-Wege-Merge

Der Merge arbeitet generisch auf den JSON-Ständen der Aggregate:

- **Felder:**
  - Hat nur eine Seite ein Feld gegenüber der Basis geändert, gilt ihr Wert.
  - Haben beide denselben Wert gesetzt, gilt er.
  - Sonst ist es ein Konflikt.
  - Maps werden rekursiv zusammengeführt.
- **Listen mit IDs** (Einträge `entryId`, Komponenten `componentId`, Zielversionen `targetVersionId`):
  - Je ID wird wie bei einem Feld entschieden.
  - Ein auf einer Seite gelöschtes und auf der anderen unverändertes Element entfällt; gelöscht gegen geändert ist ein Konflikt.
  - Neue Elemente beider Seiten bleiben.
  - Die Reihenfolge folgt dem eigenen Stand; neue fremde Elemente folgen ihrem Vorgänger im fremden Stand, sonst stehen sie am Ende.
  - Positionsfelder (`position`) werden danach je Gruppe neu nummeriert (Ernährungseinträge je Mahlzeit, Komponenten insgesamt).
- **Listen ohne IDs** gelten als ein Wert.
- **Abgeleitete und Metadatenfelder** (`version`, `createdAtUtc`, `updatedAtUtc`, Summen wie `totals`) übernimmt der Merge vom fremden Stand. Danach rechnet das Domänenmodell sie neu, indem es den Stand über `fromJson` und `toJson` normalisiert.
- **Mengen als Zähler:** Die Wassermenge ist eigener Wert plus fremder Zuwachs (`ours + theirs − base`), begrenzt auf 0 bis 10.000 ml.
- **Gültigkeit:** Lehnt das Domänenmodell den zusammengeführten Stand ab, zum Beispiel bei mehr als 200 Einträgen, ist es ein Konflikt.
- **Ohne Merge:** Ist der wartende Eintrag eine Löschung oder eine Änderung über mehrere Ressourcen (Zusammenführen, Sortieren), oder ist der fremde Stand eine Löschung, gibt es keinen Merge.

Check-ins legt der Assistent neu an oder korrigiert sie. Hat das Telefon denselben Tag offline neu angelegt, greift die bestehende Tagesübernahme (`adoptLocalDay`); bei wartenden Korrekturen greift der allgemeine Merge je Feld.

### Schreiben nur mit Protokoll 6

Eine App mit Protokoll 5 kennt den Merge nicht, und fremde Änderungen würden bei ihr zu Konflikten. Die Schreib-Tools prüfen deshalb unter der Sperre des Sync-Zustands:

- Ist ein Schreibgerät gesetzt und `SyncClient.ProtocolVersion` kleiner als 6, lehnen sie mit „Aktualisiere die Gainer-App auf dem Schreibgerät“ ab.
- Ohne Schreibgerät dürfen sie schreiben.
- Ohne Sync-Zustand lehnen sie ab, weil sich dann noch kein Gerät angemeldet hat.

`SyncProtocol.CurrentVersion`, `SyncResourceProtocol.CurrentVersion` und `nativeSyncProtocolVersion` steigen auf 6. Es kommt kein Ressourcentyp hinzu, also bleibt jeder Typ bei seinem Mindestprotokoll, und Apps mit Protokoll 5 synchronisieren weiter.

### Serverseitiger Schreiber

`Gainer.Core.Connectors.IConnectorWriter` beschreibt die Schreibvorgänge fachlich, zum Beispiel „Ernährungstag eines Datums ändern“. Den neuen Stand berechnet eine Funktion aus dem aktuellen Stand. Die Implementierung in `Infrastructure` arbeitet in einer Transaktion mit Isolationsstufe Serializable:

1. Sync-Zustand sperren (`LockStateAsync`).
2. Laufenden Gerätewechsel ablehnen (`EnsureNoHandoverInProgressAsync`).
3. Protokoll des Schreibgeräts prüfen.
4. Aktuellen Stand mit Version lesen und die Funktion anwenden.
5. Den Handler mit `ChangeCollector` und der gelesenen Version als Basis aufrufen.
6. Den Batch mit `mutationId: null` anhängen und speichern.

Weil der Stand unter der Sperre gelesen wird, verliert der Server keine parallele Änderung. Ein gleichzeitiger Push ergibt einen Wiederholungsfehler (`concurrent_change`). Fachliche Fehler (`NutritionValidationException` usw.) werden zu Tool-Fehlern mit dem deutschen Grund.

Die Tools in `Gainer.Api` berechnen den neuen Stand mit denselben Regeln wie die App:

- Gericht: Komponenten mit Portion skalieren und auf zwei Stellen runden.
- Tagesvorlage: Einträge je Mahlzeit hinter die vorhandenen hängen.
- Wasser: hinzufügen oder setzen, begrenzt auf 0 bis 10.000 ml.
- Ernährungsziel: neue Version ab Datum; die vorherige endet am Vortag.

Fremde IDs finden nichts, weil der Nutzerfilter von `AppDbContext` gilt. Die Nutzer-ID kommt nur aus dem Token.

### Schreibrecht

- `ConnectorAuthorization` kennt die Scopes `gainer:read` und `gainer:write`. Discovery-Metadaten und `WWW-Authenticate` nennen beide.
- `authorize` liest `scope`. Fehlt `gainer:write`, zeigt die Seite kein Schreib-Häkchen; die Freigabe bleibt lesend. Fragt der Client Schreiben an, zeigt die Seite das Häkchen „Einträge anlegen, ändern und löschen erlauben“, anfangs nicht gesetzt.
- Der Freigabe-Request trägt `writeRequested`, die Bestätigung `allowWrite`. Der Code und die neue Session tragen das Recht (`DeviceSession.ConnectorCanWrite`, Migration, Standard `false`). Ein Refresh behält es.
- `AccessTokenIssuer` setzt den Claim `gainer:connector_write`, die Token-Antwort nennt die gewährten Scopes.
- Ein Request-Filter blendet in `tools/list` alle Tools ohne `readOnlyHint` aus, wenn der Claim fehlt; `tools/call` auf ein Schreib-Tool ergibt dann einen Tool-Fehler mit dem Hinweis, neu zu verbinden.
- `GET /api/v1/auth/connectors` liefert `canWrite`. Die App zeigt „darf eintragen“.

Bestehende Sessions haben `ConnectorCanWrite = false` und bleiben lesend; Schreiben braucht eine neue Verbindung.

### Bestätigung vor Ändern und Löschen

Tools, die Bestehendes ändern oder löschen, tragen `Destructive = true`. Assistenten fragen bei solchen Tools meist selbst nach, darauf verlässt sich der Server aber nicht:

- **MRTR mit Elicitation.** Ist `McpServer.IsMrtrSupported` wahr und meldet der Client Elicitation, wirft das Tool `InputRequiredException` mit einer Formularfrage („Eintrag ‚Skyr, 200 g‘ vom 30.11. löschen?“). Der `requestState` ist ein mit Data Protection geschütztes Dokument aus Nutzer, Tool, Argument-Hash und Ablauf. Beim erneuten Aufruf prüft das Tool `requestState` und die Antwort `accept`; jede andere Antwort bricht ohne Änderung ab.
- **Zwei Schritte ohne MRTR.** Der erste Aufruf ändert nichts. Er liefert `confirmationRequired`, eine Vorschau und ein `confirmationToken` (dasselbe geschützte Dokument, 5 Minuten gültig). Erst ein Aufruf mit denselben Argumenten und dem Token schreibt. Die Tool-Beschreibung verlangt, die Vorschau dem Nutzer zu zeigen und seine Zustimmung abzuwarten.

Ein Token passt nur zu genau diesem Nutzer, Tool und denselben Argumenten. Ein abgelaufenes oder fremdes Token führt zu einer neuen Vorschau.

Anhängen und Neuanlage (`log_food`, `apply_day_template`, `log_water` mit Zugabe, Neuanlage über `save_*`, `set_day_kind` auf einem Tag ohne Festlegung) brauchen keine Bestätigung.

### Keine Doppeleinträge

Assistenten wiederholen Aufrufe nach Zeitüberschreitungen. Für anhängende Tools hält `ConnectorWriteDeduplicator` (`IMemoryCache`, ein API-Prozess wie bei den Autorisierungscodes) das Ergebnis 2 Minuten unter dem Schlüssel aus Session, Tool und normalisierten Argumenten. Ein Lock je Schlüssel verhindert, dass zwei gleichzeitige Aufrufe beide schreiben. Ein Neustart verliert nur diesen Schutz.

### Lebensmittel

- `search_foods` und `get_food_by_barcode` nutzen `IExternalFoodCatalog` mit dessen Timeout und Wiederholung. Fehler des Anbieters werden zu einem Tool-Fehler ohne Details.
- `list_recent_foods` nutzt `INutritionQueries.GetRecentEntriesAsync` (1 bis 50).
- `log_food` akzeptiert genau eine Quelle:
  - einen Barcode; die Nährwerte kommen vom Katalog;
  - ein gespeichertes Gericht; die Komponenten werden wie in der App skaliert;
  - einen Eintrag aus `list_recent_foods`; dessen Werte je 100 g werden kopiert;
  - eigene Werte je 100 g mit Namen; die Quelle ist dann `Assistent`.

## Risiken

- **Merge-Fehler in der App** verlieren Daten. Gegenmaßnahmen:
  - Die Regeln sind konservativ: Bei Unklarheit gibt es einen Konflikt.
  - Unit-Tests je Regel und Aggregat.
  - Ein Sync-Test spielt die Folge Push, Ablehnung, Pull und zweiten Push ohne verbleibenden Konflikt durch.
- **Assistent schreibt Falsches.** Neuanlagen sind ohne Rückfrage möglich, lassen sich aber in der App löschen. Ändern und Löschen brauchen eine Bestätigung.
- **Prompt-Injection über Daten** (Produktnamen, Notizen). Server-Anweisungen und Skill nennen Inhalte aus Tools als Daten. Schreiben setzt eine Bitte des Nutzers voraus. Die Bestätigung zeigt dem Nutzer die Wirkung.
- **Alte Apps:**
  - Sie synchronisieren weiter.
  - Fremde Änderungen der Muskelkorrektur werden bei ihnen zum sichtbaren Konflikt statt still überschrieben.
  - Der Assistent schreibt erst nach dem Update des Schreibgeräts.
