# TLA+-Modell des Offline-Syncs

`Sync.tla` modelliert das Sync-Protokoll zwischen Geräten und Server. TLC prüft es mit kleinen Schranken vollständig. Das Modell soll Protokollfehler finden, die Unit- und Integrationstests nur mit gezielt konstruierten Abläufen sehen: verlorene Antworten, späte Duplikate, fremde Änderungen zwischen Push und Pull, Schreibgerätewechsel.

Spec: `openspec/specs/offline-sync/spec.md`. Regeln: `.agents/instructions/sync.instructions.md`.

## Ausführen

```sh
scripts/check_tla.sh                # alle Prüfläufe und Gegenproben (CI)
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

Alle Konfigurationen beschreiben das Verhalten des Codes. Alle Schutzschalter stehen auf `TRUE`.

| Konfiguration | Umfang | Zustände | Zeit* |
|---|---|---|---|
| `Sync.cfg` | Kern. Zwei Geräte, eine erzwingbare Ressource (Typ wie Training). Der Assistent ändert und löscht. Dazu Konfliktlösung und Übernahme des Schreibens. | 102.086 | 14 s |
| `SyncHandover.cfg` | Wie der Kern, aber Übergabe statt Übernahme. | 71.870 | 24 s |
| `SyncNet.cfg` | Verlorene Antwort und spätes Duplikat, auch nach einer Übernahme. | 26.453 | 9 s |
| `SyncDelta.cfg` | Typ mit Body nur aus geänderten Feldern (wie `user-profile`). Kein Zusammenfassen, kein Erzwingen. | 66.745 | 11 s |
| `SyncRefs.cfg` | Eigene Übung (`RP`) und Training (`RC`), beide neu angelegt. Dazu verlorene Antworten. | 5.564 | 7 s |

\* gemessen mit `-workers 4` auf einem Raspberry Pi 5 (4 Kerne, 8 GB). Das ganze Skript mit Gegenproben dauerte dort 120 s, davon 65 s für die Prüfläufe.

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
| `NoSpuriousConflict` | Ein Konflikt entsteht nur, wenn ein anderer Akteur die Ressource geschrieben hat. |
| `NoSilentLoss` | Jede Änderung steht auf dem Server, wartet noch, wurde bewusst verworfen oder die Ressource ist gelöscht. |
| `ConvergedWhenCaughtUp` | Ein Gerät, das alles gezogen hat und für die Ressource weder wartet noch einen Konflikt hat, zeigt genau den Serverstand. |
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
- Tagesübernahme (`_adoptedLocalDay`), Profil-Ergänzungen (`onlyUserProfileFills`), Tage aus Apple Health und Körpermaße, die zwei Geräte unter derselben festen ID anlegen (`_isNewFixedDay`: Merge gegen den leeren Tag in Version 0), die Feldregeln des Merges.
- Protokollversionen, `upgrade_required`, unbekannte Ressourcentypen, Cursor-Reset durch Migration, Pull in Seiten.
- Anmeldung, Kontowechsel, Gesundheits-Einwilligung, `active_workout_exists`, Feldvalidierung, dauerhafte Ablehnungen und Datenbankfehler (`concurrent_mutation`).
- Zwei Sync-Läufe gleichzeitig auf einem Gerät (Lease), Ablauf der Übergabe nach 15 Minuten.
- Lebendigkeit: Ob jede Änderung irgendwann ankommt, prüft das Modell nicht. Es prüft nur Sicherheit, Konvergenz im Ruhezustand und Deadlock-Freiheit.
- Schranken: höchstens zwei Geräte, zwei Ressourcen und wenige Änderungen je Lauf. Fehler, die längere Abläufe brauchen, liegen außerhalb.

## Befunde

Keine offenen Befunde. Die beiden Befunde zu verlorenen Antworten auf eigene Mutationen sind mit #940 behoben (eigene Löschung wurde zum Konflikt, Delta-Typ behielt eine veraltete Arbeitskopie). Ihre Schalter `OwnTombstoneIsOwn` und `OwnBatchAdoptsServer` stehen jetzt auf `TRUE` und haben je eine Gegenprobe.

Ein neuer Befund verletzt eine Eigenschaft in einer Konfiguration. Er wird mit Gegenbeispiel als Issue gemeldet. Die Eigenschaft wird dafür nicht gelockert.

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
| `OwnTombstoneIsOwn` | `SyncNet` | `NoSpuriousConflict` | `Delete`, `Push` (Server löscht, Antwort verloren), `Pull` des eigenen Tombstones ergibt `server_deleted_local_pending` |
| `OwnBatchAdoptsServer` | `SyncDelta` | `ConvergedWhenCaughtUp` | `SrvWrite` (anderes Feld), `Update`, `Pull` (Konflikt), `Retry`, `Push` (angewendet, Antwort verloren), `Pull` behält die Arbeitskopie ohne die fremde Änderung |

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
