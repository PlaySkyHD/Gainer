# TLA+-Modell des Offline-Syncs

`Sync.tla` modelliert das Sync-Protokoll zwischen Geräten und Server. TLC prüft es mit kleinen Schranken vollständig. Das Modell soll Protokollfehler finden, die Unit- und Integrationstests nur mit gezielt konstruierten Abläufen sehen: verlorene Antworten, späte Duplikate, fremde Änderungen zwischen Push und Pull, Schreibgerätewechsel.

Spec: `openspec/specs/offline-sync/spec.md`. Regeln: `.agents/instructions/sync.instructions.md`.

## Ausführen

```sh
scripts/check_tla.sh                # alle Läufe, Gegenproben und bekannten Befunde (CI)
scripts/check_tla.sh --verify-only  # nur die fünf Prüfläufe
TLC_KEEP=1 scripts/check_tla.sh     # Konfigurationen und TLC-Ausgaben behalten
```

Voraussetzungen sind Java 11 oder neuer (lokal Java 17), `curl` und `sha256sum` oder `shasum`. Das Skript lädt `tla2tools.jar` 1.7.4 von der festen GitHub-Release-URL nach `${XDG_CACHE_HOME:-$HOME/.cache}/gainer-tla` und prüft den SHA-256.

TLC läuft mit 4 Workern (`TLC_WORKERS`), festem Fingerprint (`-fp 0`) und Breitensuche. Jede Abweichung führt zu Exit 1 und gibt die letzten Zeilen der TLC-Ausgabe mit dem Gegenbeispiel aus:

- eine Verletzung
- ein Deadlock
- eine ausbleibende erwartete Verletzung

Ein Werkzeugfehler führt zu Exit 2.

Einzelner Lauf von Hand, aus `formal/sync`:

```sh
java -cp ~/.cache/gainer-tla/tla2tools-1.7.4.jar tlc2.TLC -workers 4 -config SyncNet.cfg Sync.tla
```

## Läufe

Alle Konfigurationen beschreiben das Verhalten des Codes. Schutzschalter stehen auf `TRUE`, die Schalter der bekannten Befunde auf `FALSE`.

| Konfiguration | Umfang | Zustände | Zeit* |
|---|---|---|---|
| `Sync.cfg` | Kern. Zwei Geräte, eine erzwingbare Ressource (Typ wie Training). Der Assistent ändert und löscht. Dazu Konfliktlösung und Übernahme des Schreibens. | 102.086 | 9 s |
| `SyncHandover.cfg` | Wie der Kern, aber Übergabe statt Übernahme. | 71.870 | 8 s |
| `SyncNet.cfg` | Verlorene Antwort und spätes Duplikat, auch nach einer Übernahme. | 27.329 | 4 s |
| `SyncDelta.cfg` | Typ mit Body nur aus geänderten Feldern (wie `user-profile`). Kein Zusammenfassen, kein Erzwingen. | 68.639 | 7 s |
| `SyncRefs.cfg` | Eigene Übung (`RP`) und Training (`RC`), beide neu angelegt. Dazu verlorene Antworten. | 5.704 | 3 s |

\* gemessen mit `-workers 4` auf einem ausgelasteten Rechner mit 12 Kernen. Das ganze Skript mit Gegenproben dauerte dort 47–50 s, davon etwa 30 s für die Prüfläufe.

Die Schranken (`MaxEdits…`, `MaxForeign`, `MaxLost`, `MaxLate`, `MaxHandovers`, `MaxTakeovers`, `MaxResolutions`) begrenzen, wie oft eine Aktion vorkommt. Größere Schranken findet man mit einer Kopie der Konfiguration. Beispiel: Zwei Übernahmen in `SyncNet.cfg` mit `MaxEditsOther = 1` ergeben 833.728 Zustände in rund 60 s ohne Verletzung.

## Was modelliert ist

- **Server**:
  - Version und Inhalt je Ressource
  - Änderungsfeed (Revision = Index)
  - Quittungen je Mutation-ID mit Inhalt (`replay` oder `mutation_id_reused`)
  - Schreibgerät mit `HandoverRequired`
  - laufende Übergabe mit eingefrorener Revision
- **Prüfreihenfolge** wie in `ProcessAsync`: Quittung, Übergabe, Schreibgerät, Abhängigkeit, Handler mit Basisprüfung und Referenz. Ein Konflikt des Handlers nennt die Serverversion nur, wenn alle neueren Versionen von diesem Gerät stammen.
- **Assistent** (MCP): schreibt und löscht ohne Ursprungsmutation (Batch mit Origin `null`).
- **Gerät**:
  - Outbox je Ressource in Reihenfolge
  - lokaler Stand mit Serverversion, Snapshot, Arbeitskopie, Löschung und Tombstone
  - Pull-Cursor, Konfliktliste
  - Merker der Selbstheilung (`auto-rebase:…`, `auto-heal:…`, `auto-rebase:needs-pull`)
  - Schreibsperre der Übergabequelle
- **Outbox**:
  - Für erzwingbare Typen (`forceableAggregateTypes`) gibt es einen wartenden Stand: Neue Änderungen fassen den letzten, nie gesendeten Eintrag zusammen.
  - Andere Typen warten je Änderung einzeln.
  - Anlegen und Löschen ohne Senden heben sich auf.
  - Gesendet wird nur der Kopf je Ressource. Ein Verweis auf eine unbestätigte Anlage wartet.
- **Netz**: Eine Antwort kann verloren gehen (Timeout, 5xx), dann bleibt der Eintrag wartend. Eine früher gesendete Anfrage kann später erneut ankommen.
- **Konfliktlösung durch den Nutzer**:
  - Serverstand nutzen
  - Lokalen Stand behalten (Erzwingen)
  - Erneut senden

## Zuordnung zum Code

| Aktion im Modell | Code |
|---|---|
| `Outcome`, `DomainOutcome`, `ApplyOk` | `SyncMutationProcessor.ProcessAsync`. Übergabeprüfung: `SyncChangeFeedWriter.EnsureNoHandoverInProgressAsync`. Basisprüfung: Handler wie `WorkoutMutationHandler`. Feed: `SyncChangeFeedWriter.Append`. Quittung: `ProcessedMutation`. |
| `Stale`, `OwnAbove` | `SyncMutationProcessor.StaleBaseVersionAsync`, `NewerVersionsAreOwnAsync` |
| Code `ref` | 422 `validation_failed` bei fehlender Referenz (`SyncMutationsController`) |
| Code `notfound` | `resource_not_found` |
| `SrvWrite`, `SrvDelete` | `ConnectorWriter.WriteAsync` (Batch ohne Ursprungsmutation) |
| `Takeover` | `SyncClientRegistry.RegisterAsync` mit `takeOverWriting`; App: Merker `auto-rebase:needs-pull` |
| `BeginHandover`, `EndHandover`, `CompleteHandover` | `SyncHandoverService.BeginAsync`, `CancelAsync` bzw. Ablauf, `CompleteAsync` |
| `Create`, `Update`, `Delete`, `CanCoalesce` | `LocalSyncStore.commitMutation`, `_coalescingTail`, `_neverClaimed` (`local_sync_store.dart`) |
| `Push` | `SyncRepository._pushAsActiveWriter`, `_oldestReadyPerAggregate`, `_pushOne`, `_awaitsReference`, `_unconfirmedCreates`, `LocalSyncStore.claimMutationForSending` |
| verlorene Antwort in `Push` | `ApiClient` (DioException wird `ApiException` ohne Statuscode), `_handlePushError`, `_scheduleRetry` |
| `ClientOutcome` | `_pushClaimed`, `_handlePushError`, `_blockingOutcome`, `_recordVersionConflict` |
| `HealOrConflict` | `_tryAutoHeal`, `_rebaseOnServerVersion`, `discardLocalResource`, `_requeueIfNewer`; den Zweig `validation_failed` (Warten auf Referenz) erreicht das Modell nicht, weil `Push` bei unbestätigter Referenz nicht sendet |
| `Requeue` | `LocalConflictRecovery._requeueLocalState` |
| `Pull`, `PullTomb`, `PullUpsert` | `_pullAll`, `_applyBatch`, `_isOwnMutation`, `_waitingRows`, `_applyTombstone`, `_applyUpsert`, `_conflictOnForeignChange`, `_flagForeignChange` |
| Merge in `PullUpsert` | `mergeForeignChange`, `_replaceWaiting`, `_dropWaiting` (`foreign_change_merge.dart`) |
| `Advance` | `_advanceNextMutationBase` |
| `FinishPull` | `_syncRounds` (löscht `auto-rebase:needs-pull` nach dem Pull) |
| `HealStale` | `_healStaleConflicts` |
| `AcceptServer`, `ForceLocal`, `Retry` | `LocalConflictRecovery.acceptConflictServerState`, `forceLocalState`, `retryConflictOnCurrentServerVersion` |
| `Late` | kein Code: Netz bzw. Wiederholung durch Proxy oder Betriebssystem |

App-Dateien liegen unter `apps/mobile/lib/data/repositories/sync/`, Server-Dateien unter `src/Gainer.Infrastructure/Persistence/`.

## Eigenschaften

| Invariante | Bedeutung |
|---|---|
| `BaseMatchesReplaced` | Eine angenommene Mutation ersetzt genau die Version, auf der sie aufbaut. |
| `NoLostUpdate` | Was eine Änderung auf dem Server ersetzt, steht in ihrem Body oder wurde vom Nutzer bewusst verworfen. |
| `VersionsMonotonic` | Versionen einer Ressource steigen im Feed streng. |
| `AppliedAtMostOnce` | Jede Mutation-ID erzeugt höchstens einen Batch, auch bei Wiederholung und spätem Duplikat. |
| `OnlyWriterAccepted` | Nur Mutationen des Schreibgeräts werden angewendet. |
| `FeedFrozenDuringHandover` | Während einer Übergabe wächst der Feed nicht. |
| `NoDependencyConflict` | Eine fehlende Abhängigkeit (`dependency_not_applied`, Verweis auf unbestätigte Anlage) ist nie ein Konflikt. |
| `NoSpuriousConflict` | Ein Konflikt entsteht nur, wenn ein anderer Akteur die Ressource geschrieben hat. Ausgenommen ist Befund 1. |
| `NoSilentLoss` | Jede Änderung steht auf dem Server, wartet noch, wurde bewusst verworfen oder die Ressource ist gelöscht. |
| `ConvergedWhenCaughtUp` | Ein Gerät, das alles gezogen hat und für die Ressource weder wartet noch einen Konflikt hat, zeigt genau den Serverstand. Ausgenommen ist Befund 2. |
| Deadlock-Prüfung | Jeder Zustand außerhalb von `Settled` hat eine Folgeaktion. Kein Eintrag bleibt ohne Konflikt dauerhaft hängen. |

„Cursor überspringt nichts“ ist im Modell konstruktiv: Der Pull wendet immer Batch `cur + 1` an. Geprüft wird die Folge davon, nämlich die Konvergenz.

## Abstraktionen

- **Nutzlasten** sind Mengen eindeutiger Tokens, eines je Änderung.
  - Erzwingbare Typen senden die ganze Arbeitskopie, der Server ersetzt den Inhalt.
  - Delta-Typen senden nur das neue Token, der Server vereinigt.
- **Drei-Wege-Merge**: Wenn die Vorbedingungen des Codes erfüllt sind, gelingt er oder scheitert, nichtdeterministisch. Die Feldregeln aus `three_way_merge.dart` sind nicht modelliert.
- **Zeit** (Backoff, Ablauf der Übergabe, Lease) ist nicht modelliert. Jede Reihenfolge ist erlaubt.
- **Atomarität**: Ein Batch betrifft eine Ressource. Die Transaktionen von Server und App gelten als atomar.
- **Konfliktcodes**:
  - `stale` = `stale_base_version`
  - `notfound` = `resource_not_found`
  - `ref` = `validation_failed` bei fehlender Referenz
  - `srvdel` = `server_deleted_local_pending`
  - `reused` = `mutation_id_reused`
  - `hoip` = `handover_in_progress`
  - `inactive` = `inactive_client`
  - `dep` = `dependency_not_applied`

## Grenzen: was das Modell nicht sagen kann

- Mutationen über mehrere Ressourcen (`_spansResources`: Übungen zusammenführen, Pläne umsortieren, Körperziel) und Batches mit mehreren Ressourcen.
- Neu speicherbare Typen (`_recreatableAggregateTypes`, `_keepAfterOwnDelete`) sowie hart gelöschte Typen, die mit derselben ID neu entstehen (Cardio-Vorlage, Speichern mit Basis 0). Eine frühere Fassung modellierte sie. Ohne zweites Anlegen derselben ID unterschied sie sich aber nicht vom Kern und wurde entfernt.
- Tagesübernahme (`_adoptedLocalDay`), Profil-Ergänzungen (`onlyUserProfileFills`), die Feldregeln des Merges.
- Protokollversionen, `upgrade_required`, unbekannte Ressourcentypen, Cursor-Reset durch Migration, Pull in Seiten.
- Anmeldung, Kontowechsel, Gesundheits-Einwilligung, `active_workout_exists`, Feldvalidierung, dauerhafte Ablehnungen und Datenbankfehler (`concurrent_mutation`).
- Zwei Sync-Läufe gleichzeitig auf einem Gerät (Lease), Ablauf der Übergabe nach 15 Minuten.
- Lebendigkeit: Ob jede Änderung irgendwann ankommt, prüft das Modell nicht. Es prüft nur Sicherheit, Konvergenz im Ruhezustand und Deadlock-Freiheit.
- Schranken: höchstens zwei Geräte, zwei Ressourcen und wenige Änderungen je Lauf. Fehler, die längere Abläufe brauchen, liegen außerhalb.

## Befunde

Zwei Abläufe verletzen eine strenge Fassung der Eigenschaften. Sie sind im Code vorhanden und hier nicht behoben.

- Die Schalter `OwnTombstoneIsOwn` und `OwnBatchAdoptsServer` beschreiben eine mögliche Korrektur. Stehen beide auf `TRUE`, halten `NoSpuriousConflictStrict` und `ConvergedWhenCaughtUpStrict` in allen fünf Konfigurationen.
- Das Skript erwartet die Verletzungen (`befund-…`). TLC liest keinen Code: Wer einen Befund im Code behebt, setzt im selben PR den Schalter in den Konfigurationen auf `TRUE` und entfernt die Ausnahme aus der Invariante; die erwartete Verletzung entfällt dann aus dem Skript.

Zeilen beziehen sich auf Commit `e9b84c25`.

### 1. Eigene Löschung wird nach verlorener Antwort zum Konflikt (#940)

Ablauf (TLC, `SyncNet.cfg`, 4 Zustände): `Delete`, dann `Push` (Server löscht, Antwort geht verloren), dann `Pull` des eigenen Tombstones.

1. `_pushOne` bekommt einen Timeout (`ApiException` ohne Statuscode). `_handlePushError` ruft `_scheduleRetry` auf (`sync_repository.dart` 1777, 1830). Die Zeile bleibt `pending` mit `nextAttemptAtUtc` in der Zukunft, und der Lauf bricht nicht ab.
2. `_syncRounds` zieht im selben Durchgang (`sync_repository.dart` 416).
3. `_applyBatch` erkennt den Batch als eigenen (`own`). Die Ursprungszeile löscht er aber erst nach `_applyTombstone` (`sync_repository.dart` 975–996).
4. `_applyTombstone` beachtet `own` nur für `_recreatableAggregateTypes` (`sync_repository.dart` 1017–1019, 1029). `_waitingRows` enthält die eigene, noch wartende Löschzeile. Der Zweig `pending.isNotEmpty` legt deshalb `server_deleted_local_pending` an (`sync_repository.dart` 1034, 1063).

Folge: Nach einer erfolgreichen eigenen Löschung meldet die App, der Server habe gelöscht, obwohl kein anderer Akteur beteiligt war. Daten gehen nicht verloren; „Serverstand nutzen“ löst den Konflikt.

Möglicher Fix: Den eigenen Tombstone wie bestätigt behandeln, wenn die einzige wartende Zeile die Ursprungsmutation ist. Im Modell entspricht das `OwnTombstoneIsOwn`.

### 2. Delta-Typ behält nach „Erneut senden“ und verlorener Antwort eine veraltete Arbeitskopie (#941)

Ablauf (TLC, `SyncDelta.cfg`, 7 Zustände):

1. `Update`.
2. `SrvWrite`: Der Assistent ändert ein anderes Feld.
3. `Pull`: fremde Änderung, Konflikt.
4. `Retry`.
5. `Push`: angewendet, Antwort verloren.
6. `Pull` des eigenen Batches.

Was der Code dabei tut:

1. `retryConflictOnCurrentServerVersion` übernimmt die Arbeitskopie unverändert. Die Arbeitskopie enthält das fremde Feld nicht (`local_conflict_recovery.dart` 120–126).
2. `_applyUpsert` mit `own` und noch wartender Ursprungszeile nimmt den Zweig `old != null`. Er setzt den Snapshot auf den Serverstand, behält aber `workingCopy: old.workingCopy`, Status `pending` (`sync_repository.dart` 1250, 1284–1302).
3. Danach löscht `_applyBatch` die Ursprungszeile.

Folge: Bei `user-profile` und `training-rest-settings` zeigt die App den eigenen Stand ohne die fremde Änderung. Die Ressource steht auf `pending`, ohne dass eine Outbox-Zeile wartet. Das bleibt so bis zur nächsten Änderung dieser Ressource. Der Server hat den richtigen Stand. Erzwingbare Typen sind nicht betroffen, weil ihr Body die ganze Arbeitskopie ist.

Möglicher Fix: Den Serverstand übernehmen, wenn nach dem eigenen Batch keine Zeile der Ressource mehr wartet. Im Modell entspricht das `OwnBatchAdoptsServer`.

## Gegenproben

Jeder Schutzschalter auf `FALSE` muss die genannte Eigenschaft verletzen. `scripts/check_tla.sh` prüft das bei jedem Lauf. Der Lauf nutzt `-deadlock` und prüft nur diese eine Eigenschaft.

| Schalter auf `FALSE` | Konfiguration | Verletzt | Gegenbeispiel |
|---|---|---|---|
| `CheckBase` | `Sync` | `NoLostUpdate` | `Update`, `SrvWrite`, `Push` überschreibt die fremde Änderung |
| `CheckWriter` | `Sync` | `OnlyWriterAccepted` | Zweitgerät ändert und sendet |
| `ReplayById` | `SyncNet` | `NoSpuriousConflict` | `Delete`, `Push` (Antwort verloren), erneuter `Push` ergibt `resource_not_found` |
| `OwnOnlyRebase` | `Sync` | `NoLostUpdate` | `Update`, `SrvWrite`, `Push` (Version genannt, aufgesetzt), `Push` |
| `CoalesceUnsentOnly` | `SyncNet` | `NoSpuriousConflict` | `Update`, `Push` (Antwort verloren), `Update` in den gesendeten Eintrag, `Push` ergibt `mutation_id_reused` |
| `SeparateDeltaEntries` | `SyncDelta` | `NoSilentLoss` | zwei `Update`, das zweite ersetzt den Body des ersten |
| `AwaitReferences` | `SyncRefs` | `NoDependencyConflict` | Übung und Training anlegen, Training zuerst senden |
| `AdvanceBase` | `SyncDelta` | `NoSpuriousConflict` | zwei `Update`, `Push`, `Pull`, `Push` mit alter Basis |
| `FreezeDuringHandover` | `SyncHandover` | `FeedFrozenDuringHandover` | `BeginHandover`, `SrvWrite` |

`RebaseNeedsPull = FALSE` (Aufsetzen ohne vorherigen Pull nach einer Übernahme) verletzt nichts. Die Zustandszahl bleibt gleich, auch mit zwei Übernahmen und verlorenen Antworten. Der Grund: Der Server nennt eine Version nur, wenn alle neueren Versionen von diesem Gerät stammen (`OwnOnlyRebase`), und deren Inhalt steht schon in der lokalen Arbeitskopie. Im Rahmen des Modells ist der Merker also eine zweite Sicherung. Er schützt vor Fällen, die das Modell nicht abbildet, etwa einem zurückgesetzten lokalen Stand.

## Wann das Modell aktualisiert werden muss

Im selben PR, der eine dieser Stellen ändert:

- das Sync-Protokoll: Prüfreihenfolge in `SyncMutationProcessor`, Quittungen, Feed, Pull und Cursor, Abhängigkeiten
- Konfliktcodes und ihre Behandlung in der App (`_handlePushError`, `_tryAutoHeal`, `_applyUpsert`, `_applyTombstone`, `LocalConflictRecovery`)
- Zusammenfassen und Outbox-Reihenfolge (`_coalescingTail`, `forceableAggregateTypes`, `_oldestReadyPerAggregate`, `_advanceNextMutationBase`)
- Schreibgerät, Übernahme und Übergabe (`SyncClientRegistry`, `SyncHandoverService`, `ConnectorWriter`)
- Selbstheilung und Merge (`_rebaseOnServerVersion`, `_requeueIfNewer`, `_healStaleConflicts`, `mergeForeignChange`)

Vorgehen:

1. Aktion oder Schalter in `Sync.tla` anpassen und die Zuordnungstabelle oben nachziehen.
2. `scripts/check_tla.sh` ausführen.
3. Ein neuer Schutz bekommt einen Schalter und eine Gegenprobe in `EXPECT`.
