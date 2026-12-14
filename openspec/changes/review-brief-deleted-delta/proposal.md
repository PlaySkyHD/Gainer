# Proposal

## Why

In der Merge-Nachprüfung von `review_brief.py` verlangt das Berichtsformat für jede Datei des Delta-Scopes „gelesen am Head“. Löscht der PR eine Datei, die main geändert hat, und löst der Merge den Konflikt mit Löschen, steht die Datei mit dem Vermerk „am Head gelöscht“ im Delta-Scope; „gelesen am Head“ ist für sie nicht erfüllbar (#996). Zudem nennt das Szenario „Neuer Head verhindert zusammengesetzten Abschluss“ die Ausnahme der Anforderung („außer über eine Merge-Nachprüfung“) nicht.

## What Changes

- `review_brief.py`, `report_section`: Enthält der Delta-Scope eine am Head gelöschte Datei, ergänzt die Zeile „Delta-Abdeckung“ für diese Einträge „im Diff und Remerge-Diff geprüft“ statt „gelesen am Head“. Ohne gelöschte Delta-Datei bleibt die Zeile unverändert.
- Test in `MergeRecheckTests`: PR löscht eine Datei, main ändert sie, der Merge löst mit `git rm`.
- Spec: Szenario „Neuer Head verhindert zusammengesetzten Abschluss“ nennt die Merge-Nachprüfung als Ausnahme; neues Szenario „PR löscht eine von main geänderte Datei“ unter „Merge-Nachprüfung nach Main-Merge“.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: MODIFIED „Regelabdeckung des unabhängigen Reviews“ und „Merge-Nachprüfung nach Main-Merge“ (nur Szenarien, Anforderungstexte unverändert).

## Impact

- Betroffen: `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`, Hauptspec `agent-workflows`. Kein Produktverhalten, daher keine Zuordnung zur Kernjourney.
- Non-Goals: Vermerktext `DELETED_NOTE`, Auftrag 3 der Merge-Nachprüfung, volle Runde, Regeln für neue Review-Runden (#950).
- Security: keine neuen Daten oder Ausgaben außer Pfaden und festem Text. Breaking Changes: keine.
