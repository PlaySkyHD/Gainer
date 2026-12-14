# Proposal

## Why

Die Git-Hooks `pre-commit` und `pre-push` prüfen nur die Formatierung. Ein Commit mit ungültiger Hauptspec unter `openspec/specs/` geht lokal durch; erst die CI (`ci.yml`, Schritt „Validate merged OpenSpec specs“) meldet ihn. Im Anlassfall (#842, PR #912) verschluckte `openspec validate … | tail -1 && git commit …` den Exit-Code, und ein Archiv-Commit mit roter Hauptspec entstand (#922).

## What Changes

- Neues Skript `.githooks/check-openspec.sh`: Liegt mindestens eine übergebene Datei unter `openspec/specs/`, führt es `openspec validate --specs --strict` mit der gepinnten CLI aus `tools/openspec/` aus. Fehlschlag oder fehlende CLI beenden es mit Exit 1, die fehlende CLI mit Hinweis auf `npm ci --ignore-scripts --prefix tools/openspec`. Ohne solche Datei ruft es die CLI nicht auf.
- `.githooks/pre-commit` und `.githooks/pre-push` rufen Formatprüfung und OpenSpec-Prüfung mit derselben Dateiliste auf und melden beide Fehler in einem Lauf.
- `CONTRIBUTING.md`, Abschnitt „Git-Hooks“, nennt die OpenSpec-Prüfung.
- Test `tests/skills/test_githooks.py` mit protokollierender Fake-CLI.

Non-Goals: Validierung aktiver Changes, weitere Prüfungen im Hook, Änderungen an CI, `implement-issue` oder der Archiv-Rücknahme, index-genaue Prüfung. Kein automatisches `npm ci` im Hook.

Security: keine Auswirkungen; der Hook läuft lokal ohne Netzzugriff. Breaking Changes: Commits mit geänderter Hauptspec verlangen lokal die installierte CLI.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung „Git-Hooks validieren geänderte Hauptspecs“.

## Impact

Lokale Entwicklungsumgebung: `.githooks/*`, `CONTRIBUTING.md`, `tests/skills/test_githooks.py`. Keine APIs, Datenmodelle oder Backend-Komponenten. Querschnitt der Entwicklungsumgebung, keiner Produktjourney zugeordnet.
