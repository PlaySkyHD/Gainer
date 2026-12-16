# Design

## Context

Siehe proposal.md, „Why“. `_applyBatch` erkennt einen eigenen Batch über `_isOwnMutation` (Ursprungszeile liegt noch in der Outbox) und löscht die Ursprungszeile erst nach `_applyTombstone`/`_applyUpsert`. Beide lesen die wartenden Zeilen über `_waitingRows`. Nach bestätigter Antwort steht die Ursprungszeile schon auf `clean` und fehlt dort; nach verlorener Antwort ist sie noch wartend und lenkt beide Methoden in andere Zweige.

## Goals / Non-Goals

- Ziel: Ein eigener Batch nimmt nach verlorener Antwort denselben Weg wie nach bestätigter Antwort.
- Kein Ziel: Änderungen an fremden Batches, an `_advanceNextMutationBase`, an der Reihenfolge in `_applyBatch` oder am Modell über die beiden Schalter hinaus.

## Decisions

- **Ursprungszeile aus den wartenden Zeilen ausnehmen.** `_waitingRows` bekommt Batch und `own` und nimmt bei einem eigenen Batch die Zeile mit `batch.originMutationId` aus. `_applyTombstone` und `_applyUpsert` treffen jede weitere Entscheidung mit dieser Liste; die Fallunterscheidung steht nur in `_waitingRows`, damit `_applyUpsert` unter der Komplexitätsgrenze bleibt. Folgen: nicht neu speicherbarer Typ wird ohne Konflikt gelöscht; `training-schedule` bekommt die Löschmarke mit Status `clean`; ein Upsert findet `old == null` und übernimmt `serverEnvelope` (Tagestypen über `_adoptedLocalDay` wie nach bestätigter Antwort). Warten weitere eigene Zeilen, bleibt es beim bisherigen Verhalten (Konflikt bei Löschung, sonst Arbeitskopie mit vorgerückter Basis).
  - Verworfen: Ursprungszeile vor dem Anwenden löschen. Das ändert die Reihenfolge für alle Typen, und `_advanceNextMutationBase` braucht die Ursprungs-ID beim Anheben der Basis.
  - Verworfen: Konflikt nachträglich verwerfen. Er wäre kurz sichtbar und hielte Zeilen an.
- **Modell an den Code angleichen.** `PullTomb` prüft `pend # <<>> /\ ~(OwnTombstoneIsOwn /\ own /\ WithoutOrigin(pend, b.origin) = <<>>)`; `OwnBatchAdoptsServer` entspricht dem Code bereits. Beide Schalter stehen in allen Konfigurationen auf `TRUE`. `NoSpuriousConflict` und `ConvergedWhenCaughtUp` verlieren ihre Ausnahmen; die `…Strict`-Fassungen, die Marke `kd` und die Ursache `own_tombstone` entfallen. Die Befund-Läufe in `scripts/check_tla.sh` werden zu Gegenproben mit dem Schalter auf `FALSE`.

## Risks / Trade-offs

- [TLC findet mit angeglichener Bedingung eine neue Verletzung] → Kein Lockern der Bedingung; stoppen und mit Gegenbeispiel als neuen Befund melden.
- [Ein Upsert mit wartenden Zeilen anderer Herkunft verhält sich anders] → Die Liste nimmt nur die Zeile mit der Ursprungs-ID aus; weitere Zeilen bleiben, Test der Gegenprobe (fremder Batch) und bestehende Sync-Tests sichern das ab.

## Migration Plan

Keine Migration; reine App-Logik ohne Protokolländerung. Rücknahme durch Revert.
