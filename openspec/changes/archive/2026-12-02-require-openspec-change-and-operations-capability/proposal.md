## Why

In #157 (PR #533) und #66 (PR #536) legte das Refinement „Kein OpenSpec-Change: Backups sind Betriebsdokumentation“ fest. Die Delivery-Regeln verlangen dagegen immer einen Change; beide Delivery-Agenten folgten trotzdem der Issue-Entscheidung. Ursache: Es gibt keine Capability für Betrieb, Deploy, Backup, CI und die lokale Entwicklungsumgebung, keine Regel verbietet dem Refinement diese Entscheidung, und die PR-Vorlage relativiert den Change mit „(falls zutreffend)“. Der Maintainer hat in #534 entschieden: Jeder PR trägt genau einen OpenSpec-Change, ohne Ausnahme.

## What Changes

- Neue Capability `operations` mit dem bereits gelieferten Backup-, Restore-, Drill- und Emulator-Verhalten aus #157/#66.
- `.agents/instructions/code-review.instructions.md`, Abschnitt „OpenSpec“: Jeder PR trägt genau einen Change, auch Betriebs-, CI-, AppHost-, Skript-, Skill- und Doku-PRs; Betriebsthemen gehören in `operations`, Agent-Workflows in `agent-workflows`; ein PR ohne Change ist ein wichtiger Befund. Die Regel steht nur hier vollständig.
- `implement-issue` Schritt 1, `refine-issue` und `refinement-readiness.md` verweisen darauf: Das Refinement nennt die Ziel-Capability; „Kein OpenSpec-Change“ ist keine zulässige Refinement-Entscheidung, und der Delivery-Preflight behandelt sie als `blocked-needs-refinement`.
- `.github/pull_request_template.md`: „(falls zutreffend)“ an der Change-Checkbox entfällt.

Non-Goals: kein CI-Check, der einen Change pro PR erzwingt (Dependabot-PRs könnten ihn nicht erfüllen); keine nachträglichen Changes für andere frühere Infra-PRs; keine Specs für Deploy-Workflow, Caddy, Monitoring und Sonar; keine Änderungen an `pr-delivery` und `openspec-*`-Skills. Automatische Dependabot-PRs fallen nicht unter die Agent-Regel.

## Capabilities

### New Capabilities
- operations: Betrieb, Deploy, Backup, CI und lokale Entwicklungsumgebung; zunächst Backup, Restore, Restore-Drill und S3-Emulator im AppHost.

### Modified Capabilities
- agent-workflows: Jeder PR trägt einen OpenSpec-Change; das Refinement darf keinen Verzicht festlegen.
