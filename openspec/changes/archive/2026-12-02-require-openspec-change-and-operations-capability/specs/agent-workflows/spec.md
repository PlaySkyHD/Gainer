## ADDED Requirements

### Requirement: Jeder PR trägt einen OpenSpec-Change
Jeder von Agenten oder Menschen erstellte PR SHALL genau einen archivierten OpenSpec-Change tragen, ohne Ausnahme, auch für Betrieb, CI, AppHost, Skripte, Skills und Dokumentation. Betriebsthemen SHALL in `operations` stehen, Agent-Workflows in `agent-workflows`. Das Refinement SHALL die Ziel-Capability nennen und SHALL NOT „Kein OpenSpec-Change“ festlegen. Automatische Dependabot-PRs fallen nicht unter diese Regel.

#### Scenario: Infra-PR ohne Change
- **GIVEN** ein PR ändert nur Deploy-Skripte, CI oder den AppHost und enthält keinen Change
- **WHEN** das Review läuft
- **THEN** meldet es den fehlenden Change als Befund mit Schweregrad Wichtig.

#### Scenario: Refinement verzichtet auf Change
- **GIVEN** ein Issue hält als Refinement-Entscheidung „Kein OpenSpec-Change“ fest
- **WHEN** der Delivery-Preflight die Bereitschaft prüft
- **THEN** liefert er `blocked-needs-refinement` statt mit der Umsetzung zu beginnen.

#### Scenario: Regel steht an einer Stelle
- **GIVEN** ein Agent sucht die Regel zum OpenSpec-Change
- **WHEN** er `implement-issue`, `refine-issue` oder `refinement-readiness.md` liest
- **THEN** verweisen diese für die vollständige Regel auf `code-review.instructions.md` und nennen nur die Folge für ihren eigenen Schritt.
