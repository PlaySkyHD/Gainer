## 1. Workflow
- [x] 1.1 Job `dispatch-guard` in `mobile.yml` ergänzen, der bei Signier-/TestFlight-Dispatch außerhalb von `main` sofort mit Hinweis auf `--ref main` fehlschlägt.
- [x] 1.2 README-Hinweis zum Dispatch außerhalb von `main` ergänzen.

## 2. Validierung
- [x] 2.1 Workflow-Syntax prüfen (YAML, actionlint falls verfügbar) und Bedingung gegen PR-, Push- und Dispatch-Fälle abgleichen.
- [x] 2.2 `openspec validate fail-branch-testflight-dispatch --strict`, Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
