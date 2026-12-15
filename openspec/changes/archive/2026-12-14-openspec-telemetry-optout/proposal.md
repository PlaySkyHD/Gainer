# Proposal

## Why

Die gepinnte OpenSpec-CLI 2.3.0 sendet bei jedem Befehl ein anonymes Nutzungsereignis an `edge.openspec.dev` und fragt die npm-Registry nach Updates, solange weder `OPENSPEC_TELEMETRY`, `DO_NOT_TRACK` noch `CI` gesetzt ist. Die CI ist über `CI=true` abgedeckt, lokale Agent-Läufe rufen die CLI dagegen dutzendfach je Delivery ohne Opt-out auf (#1025).

## What Changes

- Neuer Wrapper `tools/openspec/openspec.sh`: setzt `OPENSPEC_TELEMETRY=0` (schaltet nach dem Code der CLI auch die automatische Update-Prüfung ab; ein ausdrückliches `openspec version --check` fragt die Registry weiterhin) und ruft `node_modules/.bin/openspec` relativ zum eigenen Verzeichnis mit allen Argumenten auf, aus jedem Arbeitsverzeichnis; ein gesetztes `CDPATH` lenkt ihn nicht auf eine andere Installation. Fehlt die CLI, endet er mit Exit 1 und nennt `npm ci --ignore-scripts --prefix tools/openspec`.
- `.agents/instructions/code-review.instructions.md`, Abschnitt „OpenSpec“: nennt den Wrapper statt `tools/openspec/node_modules/.bin/openspec`, mit kurzer Begründung.
- `.agents/skills/code-review/scripts/review_brief.py`: `OPENSPEC_CLI` zeigt auf den Wrapper; der Review-Brief nennt ihn.
- `.githooks/check-openspec.sh`: ruft den Wrapper auf; die Prüfung auf eine fehlende CLI mit Installationshinweis bleibt.
- `scripts/ci_changes.py`: Nur die npm-Manifeste unter `tools/openspec/` bleiben vom Backend-Job ausgenommen, damit Sonar den Wrapper analysiert.
- Tests: Wrapper (Durchreichen von Argumenten und Opt-out aus fremdem Arbeitsverzeichnis, fehlende CLI), Hook und Review-Brief nachgezogen.

Non-Goals: `.github/workflows/ci.yml` (über `CI=true` abgedeckt), die generierten `openspec-*`-Skills, die globale Nutzerkonfiguration und ein Update der CLI-Version. Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Anforderung „Pfad der gepinnten OpenSpec-CLI nennen“ nennt den Wrapper und verlangt das Telemetrie-Opt-out.

## Impact

- Nur Entwicklerwerkzeuge und Agent-Regeln; keine APIs, Datenmodelle oder Backend-Komponenten, keine App-Funktion (Kernjourney unberührt).
- Security/Datenschutz: Lokale Agent-Läufe senden keine Nutzungsdaten mehr an den CLI-Hersteller und legen keine `anonymousId` unter `HOME` an.
- `operations`, „Git-Hooks validieren geänderte Hauptspecs“, bleibt inhaltlich erfüllt: Der Wrapper sucht die CLI unter `tools/openspec/node_modules/.bin/`, Exit 1 mit Installationshinweis bleibt.
