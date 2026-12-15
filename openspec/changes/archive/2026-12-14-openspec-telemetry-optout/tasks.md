# Tasks

## 1. Wrapper

- [x] 1.1 `tools/openspec/openspec.sh` anlegen (ausführbar): setzt `OPENSPEC_TELEMETRY=0`, ruft `node_modules/.bin/openspec` relativ zum eigenen Verzeichnis per `exec` mit allen Argumenten auf; ohne CLI Exit 1 mit `npm ci --ignore-scripts --prefix tools/openspec`. Prüfung: Tests aus 3.1 und `scripts/lint.sh` (shellcheck) grün.

## 2. Aufrufer umstellen

- [x] 2.1 `.agents/instructions/code-review.instructions.md`, Abschnitt „OpenSpec“: Wrapper statt Direktpfad nennen, mit Begründung (Nutzungsstatistik und automatische Update-Prüfung aus). Prüfung: `git grep -n "node_modules/.bin/openspec" -- .agents` ohne Treffer.
- [x] 2.2 `review_brief.py`: `OPENSPEC_CLI = "tools/openspec/openspec.sh"`, `tests/skills/test_review_brief.py` nachziehen. Prüfung: `python3 -m unittest tests.skills.test_review_brief` grün.
- [x] 2.3 `.githooks/check-openspec.sh`: ruft den Wrapper auf, eigene Prüfung auf fehlende CLI mit Installationshinweis bleibt, eigenes `OPENSPEC_TELEMETRY=0` entfällt. Prüfung: `tests/skills/test_githooks.py` (Fake-CLI plus echter Wrapper, weiter `telemetry=0`) grün.

- [x] 2.4 `scripts/ci_changes.py`: Ausnahme vom Backend-Job auf die npm-Manifeste `tools/openspec/package.json` und `package-lock.json` (exakter Vergleich) verengen, damit Sonar den Wrapper analysiert. Prüfung: `tests/skills/test_ci_changes.py` (bestehender Sonar-Abgleich plus neuer Test für Manifeste, Wrapper und ähnlich benanntes Shell-Skript) grün.

## 3. Tests und Nachweis

- [x] 3.1 Wrapper-Tests in `tests/skills/test_githooks.py`: Fake-CLI protokolliert Argumente und `OPENSPEC_TELEMETRY`, Aufruf aus fremdem Arbeitsverzeichnis reicht beides durch (`0`) samt Exit-Code; ohne Fake-CLI Exit 1 mit Installationsbefehl. Rot vor dem Wrapper, grün danach.
- [x] 3.2 Nachweis mit der echten CLI: `tools/openspec/openspec.sh validate --specs --strict` mit leerem `HOME`/`XDG_CONFIG_HOME` und ohne `CI` ist grün, ohne Telemetrie-Hinweis auf stderr und ohne Datei unter `HOME`.
- [x] 3.3 `python3 -m unittest discover -s tests/skills` und `scripts/lint.sh` grün.
- [x] 3.4 Review-Befund: relativer Wrapper-Aufruf mit gesetztem `CDPATH` startet die CLI neben dem Wrapper, nicht die in einem `CDPATH`-Verzeichnis. Prüfung: `test_relative_call_ignores_cdpath` in `tests/skills/test_githooks.py` (Köder-CLI unter `CDPATH`) rot vor dem Fix, grün danach.

## Workflow follow-up

- Implementierungs-Commit, dann `tools/openspec/openspec.sh archive openspec-telemetry-optout -y`, `validate --specs --strict`, Archiv-Commit; danach Code-Review vor dem Push.
