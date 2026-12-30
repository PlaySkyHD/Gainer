---
description: 'Regeln für den Sync zwischen App und Backend.'
applyTo: 'apps/mobile/lib/data/repositories/sync/**,apps/mobile/lib/data/models/api/sync_api_models.dart,apps/mobile/lib/ui/features/sync/**,src/Gainer.Core/Sync/**,src/Gainer.Contracts/Sync/**,src/Gainer.Infrastructure/Persistence/Sync*.cs,src/Gainer.Infrastructure/Persistence/*MutationHandler.cs,src/Gainer.Api/Controllers/Sync*.cs'
paths:
  - "apps/mobile/lib/data/repositories/sync/**"
  - "apps/mobile/lib/data/models/api/sync_api_models.dart"
  - "apps/mobile/lib/ui/features/sync/**"
  - "src/Gainer.Core/Sync/**"
  - "src/Gainer.Contracts/Sync/**"
  - "src/Gainer.Infrastructure/Persistence/Sync*.cs"
  - "src/Gainer.Infrastructure/Persistence/*MutationHandler.cs"
  - "src/Gainer.Api/Controllers/Sync*.cs"
---

# Sync

- Ein wartender Stand je Ressource. Neue Änderungen fassen den noch nicht gesendeten Outbox-Eintrag zusammen; Zwischenschritte einzeln nachzuspielen erzeugt Konflikte, sobald ein früher Schritt hängt. Das gilt nur für Typen in `forceableAggregateTypes` (`local_conflict_recovery.dart`). Ein neuer Typ, dessen Mutationsbody der Arbeitskopie entspricht, kommt in diese Menge; das schaltet auch das Erzwingen bei Konflikten frei. Jeder Typ außerhalb (etwa Body nur mit geänderten Feldern wie `user-profile`) wartet je Änderung einzeln; diese Ausnahme im selben Change in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, ergänzen.
- Wartende Einträge einer Ressource fassen vier Stellen zusammen oder ersetzen sie: `_coalescingTail` (`local_sync_store.dart`, beim Speichern), `_requeueLocalState` (`local_conflict_recovery.dart`, Erzwingen und Selbstheilung), `_replaceWaiting` (`foreign_change_merge.dart`, fremde Änderung) und `adoptLocalDay` (`day_adoption.dart`, nur Typen in `_dayMerges`). Eine typspezifische Regel, etwa wie viele Einträge ein Stand braucht, gilt an jeder Stelle, die den Typ betrifft. Beim Ersetzen teilt `replacementMutations` (`local_conflict_recovery.dart`) die Einträge auf. Beim Speichern schließt `_coalescingTail` das Zusammenfassen über eigene Prüfungen aus (heute `_archives`, `_archivesOverWaitingEdits`). Jede betroffene Stelle bekommt einen Test (Vorbild `saved_food_sync_test.dart`, PR #853).
- Der Server liefert je Version einen Batch, die App wendet jeden einzeln an. Eine Merge-Regel für wartende Änderungen (`mergeForeignChange`, `adoptLocalDay`) gilt deshalb auch für den zweiten fremden Stand, bevor die eigene Änderung bestätigt ist. Was nur aus dem unbestätigten Stand hervorgeht (etwa „gesetzt“ statt „addiert“), bleibt bis zur Bestätigung erhalten. Je Regel ein Test mit zwei fremden Ständen im selben Pull, einer davon gleich dem eigenen Stand (Vorbild `foreign_change_merge_test.dart`, `WaterOwnShare`, PR #1296).
- Abhängigkeiten zuerst senden (Übung vor Training). Eine fehlende Referenz ist kein Konflikt, sondern ein Grund zu warten.
- Ist das Gerät nicht Schreibgerät, sieht der Nutzer das sofort und kann übernehmen. Sonst sammeln sich unbemerkt Änderungen.
- Datenbankfehler nicht als Versionskonflikt melden. Ein Unique-Fehler als `stale_base_version` erscheint in der App als „neuere Version auf dem Server“, auch mit nur einem Gerät, und die Selbstheilung greift nicht. Unerklärliche Konflikte zuerst als Integrationstest gegen Postgres nachstellen.
- Neue Sync-Ressource ⇒ Protokollversion erhöhen. Alte Apps brechen den Pull bei unbekanntem Typ ab und rücken den Cursor nicht vor. Den Typ in `SyncResourceProtocol` mit Mindestprotokoll eintragen und `SyncProtocol.CurrentVersion` sowie `nativeSyncProtocolVersion` erhöhen.
- Neues optionales Feld einer bestehenden Ressource ohne höheres Mindestprotokoll des Typs: Ältere Apps schreiben und senden Stände ohne das Feld, auch wartende, die erst nach dem App-Update hinausgehen. Ein fehlendes Feld heißt überall „unverändert“, nie „leer“:
  - Server: behält den gespeicherten Wert (Vorbild `CardioBlockRows.Merge`).
  - Modell: schreibt ein beim Lesen fehlendes Feld nicht als `null` oder Vorgabewert zurück (`PlanCardioBlock` in `cardio_block.dart`).
  - Codec: sendet das Feld nur, wenn der Body es enthält, und eine bewusste Löschung ausdrücklich (`SyncPayloadCodec._cardioBlock`).
  - Merge: ergänzt es im eigenen Stand aus der Basis (`_keepCardioFields` in `three_way_merge.dart`).

  Je Feld ein Merge-Test, dessen eigener Stand ohne das Feld durch `fromJson` und `toJson` des neuen Modells gelaufen ist (Vorbild `cardio_block_sync_test.dart`, #1186).
- Gelten Werte eines Objekts nur zusammen (von/bis, Art mit ihren Parametern), kommt sein Schlüssel in `_opaqueKeys` (`three_way_merge.dart`). Sonst mischt der Merge die Felder zweier Seiten. Der Test ändert auf beiden Seiten verschiedene Felder desselben Objekts, mit einem Objekt in der Basis, und erwartet einen Konflikt (Vorbild `plan_repetition_target_sync_test.dart`, #1349).
- Erhöht ein Change die Protokollversion, auch für neue Felder einer bestehenden Ressource, steht die neue Zahl nur in den Konstanten:
  - `SyncProtocol.<Feature>Version` und `SyncProtocol.CurrentVersion` (`src/Gainer.Contracts/Sync/SyncContracts.cs`);
  - `SyncResourceProtocol.Protocol<Zahlwort>` und `SyncResourceProtocol.CurrentVersion` (`src/Gainer.Core/Sync/SyncResourceProtocol.cs`), beide Konstanten auch in `SyncContractTests.CoreProtocolNumbersMatchTheContract` ergänzen;
  - `nativeSyncProtocolVersion` (`apps/mobile/lib/data/repositories/sync/sync_protocol.dart`).

  Neue Tests nehmen die Konstanten, für die ältere App `SyncProtocol.<Feature>Version - 1` (Dart: `nativeSyncProtocolVersion - 1`), und tragen die Zahl nicht im Namen. Neue Spec-Anforderungen tragen die Zahl nicht im Titel („Strecke der Einheit im Sync“) und nennen im Text die Konstante. Grund: Welche Nummer frei ist, entscheidet erst der Merge.

  Steigt das Mindestprotokoll eines bestehenden Typs (`SyncResourceProtocol.MinimumVersions`), vor dem Archivieren die Hauptspecs nach seiner bisherigen Nummer M und deren Konstante `SyncProtocol.<Alt>Version` durchsuchen:

  ```
  git grep -n -i -E -e 'protok.*[^0-9]<M>([^0-9]|$)' -e '<Alt>Version' origin/main -- openspec/specs
  ```

  Jede Anforderung, die diese Angabe für den Typ trägt, kommt als MODIFIED mit der neuen Konstante in den Delta, bei einer Nummer im Titel zusätzlich als RENAMED. Angaben zu anderen Typen bleiben, auch in derselben Anforderung. Grund: Seit #1192 nannten zwei Hauptspecs für den Rhythmus weiter Protokoll 11.
- Bekommt der Branch beim Merge eine andere Nummer, im Merge-Commit die alte Nummer N und N-1 in den eigenen Dateien suchen, als Ziffer und als Zahlwort (auch innerhalb von Namen):

  ```
  git grep -n -i -E -e '(^|[^0-9])(<N-1>|<N>)([^0-9]|$)' -e '<Zahlwort N-1>|<Zahlwort N>' -- $(git diff --name-only --diff-filter=d origin/main...HEAD -- . ':!*.json' ':!*.g.dart' ':!*.g.swift') | grep -i -E 'protok|protocol|version'
  ```

  Jeden Treffer prüfen. Was die eigene Version oder den Stand vor dem eigenen Change meint, wird angepasst. Was eine ältere App oder eine andere Ressource meint, bleibt. Der eigene Archiv-Change und die von ihm geänderten Hauptspecs gehören dazu, archivierte Changes anderer Issues bleiben unverändert.
- Schreibt der MCP-Server einen neuen Ressourcentyp, braucht `three_way_merge.dart` Regeln dafür (Protokoll siehe `backend.instructions.md`, „MCP-Connector“). Ausnahme: Ein Typ darf ohne Regeln bleiben, wenn eine fremde Änderung bewusst als sichtbarer Konflikt endet; Typ und Grund stehen dann im Doc-Kommentar von `supportsThreeWayMerge` und in der Spec `offline-sync`, Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“. Erzwingbar muss der Typ dafür nicht sein. Heute gilt das für `body-goal` und `cardio-session` (#833).
