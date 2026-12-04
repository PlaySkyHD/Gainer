# Design

## Kontext

OpenSpec wird in `tools/openspec/package.json` exakt gepinnt und nur von der CI (`openspec.yml`) und Agenten genutzt. Dependabot kennt das Verzeichnis bisher nur über Security-Updates (Gruppe `npm_and_yarn`).

## Entscheidungen

- Eintrag nach dem Muster des `nuget`-Eintrags: `groups.<name>.patterns: ["*"]` mit `update-types: [minor, patch]`. Laut GitHub-Doku (`dependabot-options-reference.md`, „`update-types` (`groups`)“) begrenzt das die Gruppe; Updates außerhalb einer Gruppe, also Majors, öffnet Dependabot einzeln.
- Intervall monatlich: reines CI-Werkzeug, geringe PR-Last.
- Verworfen: `ignore` für Majors – blockiert genau den Weg, der Security-Updates bei exakt gepinnten transitiven Paketen ermöglicht. Verworfen: `overrides` für `cross-spawn` – umgeht den Pin von OpenSpec, ohne fehlende Version-Updates zu beheben.
- Test ohne PyYAML (wie `test_workflow_checkout_refs.py`): den Listeneintrag zeilenbasiert vom `- package-ecosystem: npm` bis zum nächsten Listeneintrag lesen und Werte prüfen. Keine neue Dependency.

## Risiken

- Ein Major-PR kann wie #617 an strengerer Validierung scheitern; das ist gewollt sichtbar und wird im PR bewusst behoben.
