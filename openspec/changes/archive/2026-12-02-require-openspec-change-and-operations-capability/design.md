## Context

Die Regel „Ein PR trägt genau einen Change“ stand bisher nur in der Review-Instruction, ohne Ziel-Capability für Betriebsthemen. Das Refinement konnte deshalb „Kein OpenSpec-Change“ festhalten, und die Delivery übernahm das.

## Decisions

- **Eine vollständige Regelstelle.** Die Regel steht vollständig in `code-review.instructions.md`. `implement-issue`, `refine-issue` und `refinement-readiness.md` verweisen nur darauf, damit keine Kopien auseinanderlaufen.
- **Neue Capability `operations` statt Ausnahme.** Verworfen: eine Pfadliste für Infra-PRs ohne Change. #536 änderte auch AppHost und Integrationstests; eine Pfadliste hätte diesen PR nicht abgedeckt, und Verhalten wie „Exit 64 bei Nicht-S3-Repository“ ist prüfbar spezifizierbar.
- **Specs beschreiben heutiges Verhalten.** Die fünf Anforderungen sind gegen `deploy/scripts/backup.sh`, `restore.sh`, `deploy/systemd/gainer-backup.*`, `.github/workflows/backup-drill.yml`, `scripts/Test-BackupRestoreDrill.sh`, `src/Gainer.AppHost/Program.cs` und `deploy/RUNBOOK.md` geprüft. Prüfende Tests sind der vorhandene Restore-Drill, `systemd-analyze verify` im Drill-Workflow und `AppHostTopologyTests`.
- **Kein CI-Zwang.** Dependabot-PRs könnten ihn nicht erfüllen; das Review meldet einen fehlenden Change als Befund.

## Risks

- Kleine Doku-PRs werden etwas aufwendiger. Das ist gewollt: Das Ergebnis soll nicht mehr vom Agenten abhängen.
