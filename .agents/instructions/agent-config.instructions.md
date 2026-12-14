---
description: 'Skills, Instructions und Helferskripte der Agents.'
applyTo: '.agents/**,.claude/**,scripts/**,tests/skills/**'
paths:
  - ".agents/**"
  - ".claude/**"
  - "scripts/**"
  - "tests/skills/**"
---

# Agent-Konfiguration

- Quelle ist `.agents/`. `.claude/skills/<name>` und `.claude/rules/<name>.md` sind relative Symlinks darauf, nie Kopien. Skill-Schichten: `.agents/skills/architecture.md`.
- Neuer Skill: `.agents/skills/<name>/SKILL.md` anlegen, Ordnername gleich `name:` im Frontmatter, dann `ln -s ../../.agents/skills/<name> .claude/skills/<name>`.
- Neue Instruction: `.agents/instructions/<name>.instructions.md` mit `applyTo` (Copilot) und `paths:` (Claude) im Frontmatter, dann `ln -s ../../.agents/instructions/<name>.instructions.md .claude/rules/<name>.md`. Ohne `paths:` lädt Claude die Regel in jede Sitzung.
- Eine Regel gehört dorthin, wo sie bei Bedarf geladen wird: in den Skill, der den Schritt ausführt, in eine Instruction mit `paths:` für die betroffenen Dateien oder in eine automatische Prüfung. Es gibt keine global gelesene Lessons-Datei; `CLAUDE.md` enthält nur Verweise.
- Regeln und Skills gelten für alle Mitwirkenden: keine Host-Pfade, keine Schritte für eine bestimmte Maschine oder Agent-Umgebung (z. B. `sg docker`, Speicherplatz, Shell-Eigenheiten eines Harness). Solche Einrichtung gehört in die eigene Umgebung, nicht ins Repo.
- Instructions beschreiben Gainer-Konventionen in wenigen Zeilen. Keine allgemeinen Vorlagen aus anderen Projekten übernehmen.
- Python, Shell-Skripte und Workflows prüft `scripts/lint.sh` lokal wie im CI-Job `lint`: Ruff (Konfiguration in `pyproject.toml`), Mypy, complexipy (kognitive Komplexität wie Sonar S3776, höchstens 15), shellcheck, actionlint und zizmor. Automatisch beheben: `ruff check --fix`, `ruff format`. Die Werkzeuge pinnt `tools/lint/requirements.txt`.
- Sonar (`playskyhd_gainer_backend`) analysiert auch `scripts/**`, `.agents/skills/*/scripts/*.py`, `tests/skills/*.py` und Shell-Skripte. Diese Befunde meldet lokal kein Werkzeug:
  - `python:S5778`: genau ein möglicherweise werfender Aufruf je `assertRaises`-Block. Fixtures und Argumente vor dem `with` in Variablen bauen.
  - `pythonsecurity:S8705`: Werte aus CLI-Argumenten nicht in die argv von `subprocess` geben. Refs über stdin auflösen (`git cat-file --batch-check='%(objectname) %(objecttype)'` mit `<ref>^{commit}`), danach nur die geprüfte SHA verwenden. Vorbild `resolve_commit` in `.agents/skills/release/scripts/collect_release_changes.py`.
  - `pythonsecurity:S8707`: Dateipfade aus CLI-Argumenten nicht ungeprüft öffnen. Pfad per `os.path.realpath` auflösen und nur unterhalb erlaubter Verzeichnisse (etwa Arbeits- oder Temp-Verzeichnis, Prüfung `resolved.startswith(base + os.sep)`) lesen. Vorbild `safe_path` in `.agents/skills/refinement/scripts/publish_issue_body.py`.
  - `python:S6353`: in Regex `\d` statt `[0-9]`.
  - `python:S1192`: ein String-Literal, das in einer Datei dreimal oder öfter vorkommt, als Konstante anlegen. Sonar zählt nur Literale ab 5 Zeichen, die nicht nur aus ASCII-Buchstaben, Ziffern, `_` und `-` bestehen, ohne f-Strings, Docstrings, Format- und Farbmuster, und prüft keine Dateien, deren Name mit `test` beginnt (`tests/skills/test_*.py`; `tests/skills/script_module.py` bleibt erfasst). Quelle: SonarPython `StringLiteralDuplicationCheck`.
  - `python:S8786`/`python:S6019`: in Regex keine benachbarten Quantoren, die dieselben Zeichen fressen (`\s+(.*)`, `\s*#*\s*`), und kein `.*?` vor einem optionalen Rest. Stattdessen disjunkte Klassen (`\s+(\S.*)`) und Nachbearbeitung per `strip`/`rstrip`. Vorbild `_HEADING` und `_BULLET` in `scripts/release_app_notes.py`.
  - `python:S2190`: Rekursion braucht einen erkennbaren Abbruch. Bei Baum-Durchläufen mit rekursiven Comprehensions eine iterative Arbeitsliste bevorzugen; allein ein endlicher Kinderbaum ist für Sonar kein verlässlicher Abbruchnachweis. Vorbild `nested_blocks` in `scripts/pr_wait.py`.
  - `python:S3516`: Mehrere `return`-Anweisungen mit demselben Wert vermeiden beziehungsweise zusammenführen. Bei reinen SessionStart-Hooks, deren Funktionsrückgabe nicht ausgewertet wird und deren Normal-/Warnpfade mit Exit 0 enden sollen, `main` ohne Wert-Rückgabe schreiben und am Skriptende nur `main()` aufrufen; Prozess-Exit 0 per Subprozess prüfen. Vorbild `main` in `.agents/hooks/stale_checkout_notice.py`. Benötigte Rückgabewerte und unterschiedliche CLI-Exitcodes erhalten.
  - `python:S5906`: Spezifische Assertions verwenden, etwa `assertLessEqual(a, b)` statt `assertTrue(a <= b)`.
  - `python:S5754`: `except SystemExit`, `except BaseException` und blankes `except:` brauchen im Zweig `raise` oder `sys.exit(…)`; `except SystemExit: return 1` ist ein Verstoß. Argparse-Fehler über eine `ArgumentParser`-Unterklasse melden, deren `error()` `ValueError` wirft, und in `main` mit Exit 1 behandeln. Vorbild `Parser` in `.agents/skills/leaving-pr-comments/scripts/reply_review_comment.py`.
  - `python:S6395`: keine nicht-einfangende Gruppe `(?:…)` ohne Quantor, außer um eine Alternative mit `|`; also `[a-z]{0,3}` statt `(?:[a-z]{0,3})`, auch bei Folgen wie `(?:ab)`. Vorbild `REPO` in `.agents/skills/leaving-pr-comments/scripts/reply_review_comment.py`.
  - `python:S5899`: In einer Klasse, die direkt von `unittest.TestCase` erbt, braucht eine Methode ohne Dekorator und ohne Parameter außer `self`, die von keiner Methode der Klasse aufgerufen wird, den Präfix `test` oder `_`; sonst als Modulfunktion schreiben. Vorbild `logged_calls` in `tests/skills/test_githooks.py`.
  - Shell: `shell.instructions.md`.
- Sonar-Gate: Neue Zeilen in `.agents/skills/*/scripts/*.py`, `.agents/hooks/*.py` und `tests/skills/*.py` brauchen mindestens 80 % Coverage; `scripts/**` nimmt Sonar von der Coverage aus. Zusätzlich gilt `fail_under = 80` in `.coveragerc-skills` für den Gesamtbericht. Gemessen wird nur der Testprozess; Tests, die ein Skript per `subprocess` starten, zählen nicht. Neue Skripte im Test über `main(argv)` aufrufen, höchstens ein Subprozess-Test für den CLI-Einstieg (Vorbild `run_script` in `tests/skills/test_review_brief.py`). Lokal wie Schritt „Python tests with coverage“ im Job `lint` von `.github/workflows/ci.yml` messen, mit `COVERAGE_FILE` im Temp-Verzeichnis. `.coverage` ist gitignored. Außerdem höchstens 3 % Duplikation im neuen Code, auch unter `scripts/**`, `.agents/**` und `tests/skills/**`; lokal prüft das kein Werkzeug. Helfer eines Vorbild-Skripts importieren statt kopieren: in `scripts/` per `sys.path.insert(0, str(Path(__file__).resolve().parent))` und `import <skript>` (Vorbild `scripts/release_guard.py`), aus Skill-Skripten über `parents[4] / "scripts"` (Vorbild `reply_review_comment.py`).
