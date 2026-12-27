# Proposal: Stand der Datenschutzseite im Refinement

## Why

#1316 änderte den Text von `/datenschutz`, aber nicht „Stand: …“; erst die zweite Review-Runde meldete es. Bei #1044 brauchte dieselbe Lücke einen eigenen Commit. Die Refinement-Regel zur Datenschutzseite nennt das Datum nicht (#1321).

## What Changes

- Die Regel nimmt „Stand: …“ in den Scope, wenn ein Issue den Text der Seite inhaltlich ändert. Reine Tippfehler und Umformulierungen ohne geänderte Aussage ändern es nicht.

## Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Stand der Datenschutzseite mitziehen“.

## Impact

- `.agents/skills/refinement-readiness.md`. Kein Produktcode.
