# Proposal

## Why

Bei PR #592 (Issue #590) schrieb das Refinement für `mobile.yml` den Checkout eines Input-Refs in Jobs mit main-Cache vor. CodeQL meldete sechs High-Alerts `actions/cache-poisoning` (30–35), obwohl jeder Job den Ref vorher als Commit auf `main` prüft. Weder Refinement noch Umsetzung sahen das voraus, weil `.agents/instructions/repository.instructions.md` keine Regel für variable Checkout-Refs nennt. Das kostete einen CI-Zyklus, ein zurückgenommenes Archiv und eine Review-Runde (Issue #594).

## What Changes

- `repository.instructions.md`, Abschnitt „Workflows“: Regel, dass Jobs in Workflows mit main-Cache-Kontext einen variablen Ref nur nach einer main-Prüfung auschecken, mit beiden zulässigen Mustern (Prüfschritt im selben Job wie in `mobile.yml`, Prüfjob mit Output wie `resolve-ref` in `deploy.yml`), der belegten Vorhersage, wann CodeQL `actions/cache-poisoning` trotzdem meldet, und dem Umgang mit diesem Alert.
- Neuer Offline-Test `tests/skills/test_workflow_checkout_refs.py` prüft die Invariante über alle `.github/workflows/*.yml`, ohne PyYAML.

Non-Goals: keine Änderung an Workflows, kein Wiederöffnen der Alerts 30–35, keine eigenen CodeQL-Modelle, keine Umbenennung von Ref-Variablen zur Umgehung der Heuristik.

Security: Die Regel schreibt die bestehende Absicherung gegen Cache Poisoning fest; der Test verhindert, dass ein neuer Job einen ungeprüften Ref im main-Cache-Kontext auscheckt. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Checkout-Invariante variabler Refs und zu ihrem Test.

## Impact

- `.agents/instructions/repository.instructions.md`
- `tests/skills/test_workflow_checkout_refs.py` (neu, läuft in `skills.yml` über `unittest discover`)
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Werkzeuge außerhalb der privaten Kernjourney.
