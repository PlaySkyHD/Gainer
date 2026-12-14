# Mitwirken an Gainer

## Arbeitsweise

Änderungen folgen den Requirements, dem Design und den Tasks des aktiven OpenSpec-Changes. Halte jeden Schritt klein, fachlich fokussiert und nachvollziehbar. Neue APIs, Abhängigkeiten oder Produktfunktionen dürfen nicht ohne passende Planung eingeführt werden.

## Definition of Done

Eine Aufgabe ist erst abgeschlossen, wenn:

- die beschriebenen Akzeptanzkriterien erfüllt sind,
- relevante Unit-, Integrations-, Architektur-, Contract- oder Widget-Tests ergänzt wurden,
- Nutzerisolation und Fehlerpfade bei betroffenen Datenzugriffen geprüft wurden,
- keine Secrets oder persönlichen Fitnessdaten in Quellcode, Logs oder Testartefakten stehen,
- Dokumentation und generierte Verträge bei Bedarf aktualisiert sind,
- **betroffene Builds und Tests nach jedem Task grün** sind,
- die Checkbox in der OpenSpec-Taskliste erst nach erfolgreicher Verifikation gesetzt wurde.
- der Change vor dem Merge mit `openspec archive <change> -y` archiviert ist und `openspec validate --specs --strict` besteht.

Für die vollständige lokale Prüfung:

```powershell
pwsh ./scripts/verify.ps1
```

### Git-Hooks

Einmal je Clone (gilt für alle Worktrees):

```bash
git config core.hooksPath .githooks
```

`pre-commit` prüft die Formatierung der gestagten Dateien, `pre-push` die aller Dateien, die der Branch gegenüber `origin/main` ändert: `dart format` für die App, `dotnet format whitespace` für C#, mit denselben Regeln wie die CI (etwa 2 s). Ist eine Datei unter `openspec/specs/` betroffen, führen beide Hooks zusätzlich `openspec validate --specs --strict` mit der gepinnten CLI aus `tools/openspec/` aus (etwa 1 s); fehlt die CLI, brechen sie mit dem Hinweis auf `npm ci --ignore-scripts --prefix tools/openspec` ab. Scheitern beide Prüfungen, melden die Hooks beide. Analyse, Stilregeln und Tests prüft die CI.

## Commits

Implementierungscommits verwenden Conventional Commits:

```text
<type>(<optionaler-scope>): <kurze beschreibung>
```

Geeignete Typen sind:

- `feat`: neue fachliche Funktion,
- `fix`: Fehlerkorrektur,
- `test`: ausschließlich Tests,
- `docs`: ausschließlich Dokumentation,
- `build`: Buildsystem oder Abhängigkeiten,
- `ci`: CI-Konfiguration,
- `refactor`: Verhaltensneutrale Umstrukturierung,
- `chore`: sonstige Wartung.

Beispiele:

```text
feat(sync): add idempotent mutation receipt
test(access): cover cross-user workout lookup
build(mobile): pin pigeon dependency
```

Ein Commit soll genau einen verständlichen Zweck haben. Breaking Changes müssen im Commit-Body mit `BREAKING CHANGE:` erläutert werden; für den Greenfield-MVP sind sie nur nach Anpassung der OpenSpec-Artefakte zulässig.

## Pull Requests

Beschreibe das gelöste Problem, den betroffenen OpenSpec-Task, die Sicherheits- und Datenfolgen sowie die ausgeführten Prüfungen. Vermische keine unabhängigen Refactorings mit einer Fachänderung.
