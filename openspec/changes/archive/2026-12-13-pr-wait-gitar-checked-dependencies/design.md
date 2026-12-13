# Design

## Entscheidungen

- **Ein Status je Block.** `dependency_total` wählt aus dem Zähler den erwarteten Paketstatus: `0/<N>` erwartet `Not checked`, `<N>/<N>` erwartet `No advisories` und zusätzlich das Badge `No known advisories`. Gemischte Blöcke bleiben Handlung.
- **Exakter Badge-Vergleich.** Die Badge-Liste des Unterabschnitts muss genau `[<zähler>]` beziehungsweise `[<zähler>, "No known advisories"]` sein. Ein zusätzliches Badge (etwa eine Advisory-Zahl), ein fehlendes oder vertauschtes bleibt Handlung.
- **Paarvergleich.** `dependency_total` liefert `(checked, total)`; `verification_reason` vergleicht diese Paare mit dem Elternzähler `Dependencies <checked>/<total> checked`. So wird `6/7` gegen `7/7` und `7/8` gegen `7/7` Handlung.

## Verworfen

- Nur auf `No known advisories` prüfen und Zähler ignorieren: eine Teilprüfung `6/7` gälte als neutral.
- Jeden Verification-Block neben „✅ Approved“ als neutral werten: „Approved“ beweist keine Befundfreiheit (`.agents/skills/code-review/SKILL.md`).
