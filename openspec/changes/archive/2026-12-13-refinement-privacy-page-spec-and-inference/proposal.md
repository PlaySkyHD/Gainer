# Proposal

## Why

Zwei Lücken im Datenschutz-Punkt der Designphase (`.agents/skills/refinement-readiness.md`):

- #933: Der Punkt verlangt die Prüfung von `/datenschutz` in `deploy/Caddyfile`, sagt aber nicht, wo die Anforderungen an deren Text stehen. Sie stehen als 8 Requirements „Datenschutzseite nennt …“ in `openspec/specs/ios-app/spec.md`, nicht in der Spec des Features. Bei #930 fiel das nur durch Zufall auf; `openspec validate` und CI hätten den Widerspruch zwischen Seite und Spec nicht bemerkt. Der im Issue zusätzlich genannte Edge-Smoke ist überholt: #938/#939 haben die Wortlaut-`grep`s aus „Smoke-test the API edge proxy“ entfernt.
- #928: Der Punkt verlangt nicht, nachzurechnen, ob sichtbar bleibende Werte einen ausgeblendeten Wert verraten. #843 stützte die Entscheidung „Energie bleibt bei ausgeblendetem Körpergewicht sichtbar“ auf eine ungeprüfte Annahme; Review von PR #925 zeigte, dass Energie und Dauer das Gewicht auf etwa 1 kg verraten.

## What Changes

- Der Datenschutz-Punkt in `refinement-readiness.md` erhält einen Satz mit dem Ort der Requirements „Datenschutzseite nennt …“ (Spec `ios-app`) und dem `git grep`-Befehl für alte Satzteile.
- Direkt danach ein neuer Punkt: Rückschlussrechnung bei ausgeblendeten Werten mit Genauigkeit, zwei zulässige Ausgänge, Beispiel #843/#930.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: zwei neue Anforderungen an das Refinement-Design (Abgleich der Datenschutzseite gegen die Spec `ios-app`; Rückschluss auf ausgeblendete Werte).

## Impact

- Betroffen: `.agents/skills/refinement-readiness.md`, Spec `agent-workflows`. Kein Code, keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Security: keine Auswirkung. Breaking Changes: keine.
- Non-Goals: kein Edge-Smoke/`ci.yml` (Wortlaut-Tests ausgeschlossen, `testing.instructions.md`), keine Nachprüfung bestehender Seiten (Wochenseite #842), kein Code unter `src/`.
