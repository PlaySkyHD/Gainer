# Design

## Context

`scripts/lint.sh` ruft alle Werkzeuge über `check <label> <befehl>` auf und sammelt jedes Scheitern in `failed`. Ein fehlendes Werkzeug scheitert dort wie ein Befund. Die Dateilisten kommen aus `git ls-files` und enthalten damit nur den Index. Der CI-Job `lint` installiert die Werkzeuge in `$RUNNER_TEMP/lint-env` und legt sie per `GITHUB_PATH` in den `PATH`; dort ist jede Datei getrackt.

## Goals / Non-Goals

**Goals:**
- Unvollständige Umgebung (Exit 2) von Befund (Exit 1) unterscheidbar machen.
- Eine `.venv-lint` im Worktree ohne PATH-Anpassung nutzen.
- Lokal dieselben Dateien prüfen, die nach `git add` in die CI kämen.

**Non-Goals:**
- Keine automatische Installation, kein Netzwerkzugriff aus `lint.sh`.
- Keine Änderung am CI-Job `lint`.

## Decisions

- **Werkzeugprüfung vor allen Prüfungen mit `command -v`.** Alternativ ließe sich Exit 127 je `check` auswerten. Das würde aber Befunde und fehlende Werkzeuge im selben Lauf mischen und die Ausgabe der übrigen Prüfungen mit `command not found` füllen. Die Vorabprüfung endet sauber, bevor eine Prüfung startet.
- **Exit 2 für „Umgebung unvollständig“.** `cd` zur Git-Wurzel endet bereits mit Exit 2; beide Fälle sind „nicht geprüft“. Exit 1 bleibt Befund.
- **`.venv-lint/bin` nur, wenn vorhanden, vorn an `PATH`.** So gewinnt die gepinnte venv vor zufällig global installierten Versionen; ohne venv bleibt der vorhandene `PATH` (CI) unverändert.
- **Dateiauswahl `git ls-files --deduplicate --cached --others --exclude-standard`.** `--others --exclude-standard` nimmt neue, nicht ignorierte Dateien auf. `--deduplicate` verhindert Mehrfachnennungen bei Merge-Konflikten (ohne die Option nennt `git ls-files` einen Konfliktpfad je Stufe, geprüft mit Git 2.47). Ein Filter `[[ -e ]]` lässt im Arbeitsbaum gelöschte, noch getrackte Pfade weg, damit Ruff und Mypy keine fehlenden Pfade bekommen. Die Liste wird mit `-z` NUL-getrennt gelesen, weil Git Pfade mit Sonderzeichen sonst in Anführungszeichen setzt und der Filter sie verwürfe (Review-Befund). Jeder Pfad erhält ein führendes `./`, damit ein erstes Zeichen wie `-` (Option) oder `@` (Mypy-Argumentdatei) nicht umgedeutet wird (Review-Befunde).
- **Test mit Temp-Repo und Stub-Werkzeugen** nach dem Muster von `tests/skills/test_githooks.py`: `lint.sh` wird in ein Temp-Git-Repo kopiert, `scripts/check_skill_layers.py` durch einen Stub ersetzt, und die Stub-Werkzeuge protokollieren ihre Argumente. So läuft der Test ohne installierte Lint-Werkzeuge.

## Risks / Trade-offs

- [Eine lokale Datei, die nicht ignoriert, aber auch nicht für einen Commit gedacht ist, wird jetzt geprüft] → Gewollt: Ein späteres `git add` brächte sie in die CI. Sie gehört sonst in `.gitignore`.
- [Python < 3.13 legt in der venv keine eigene `.gitignore` an] → `.venv-lint/` steht in der Repo-`.gitignore`.
- [`--deduplicate` braucht Git ≥ 2.31] → Ubuntu-Runner und gängige Entwicklungsumgebungen liegen deutlich darüber.
