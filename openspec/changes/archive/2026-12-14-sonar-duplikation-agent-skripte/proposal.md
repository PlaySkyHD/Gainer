## Why

Drei Deliveries fanden Python-Sonar-Befunde in Agent-Skripten erst im Gate nach lokal grünen Prüfungen: Duplikation 4,6 % statt höchstens 3 % in PR #992 (`affected_flutter_tests.py` kopierte `git`/`resolve_commit` aus `check_dart_cognitive_complexity.py`, Issue #993), `python:S5754` und `python:S6395` (Issue #1017) sowie `python:S5899` (Issue #1027). `.agents/instructions/agent-config.instructions.md` nennt im „Sonar-Gate“ nur die Coverage; die 3-%-Grenze steht nur in `backend.instructions.md`, das für `scripts/**`, `.agents/**` und `tests/skills/**` nicht lädt. Ruff erkennt keine der drei Regeln.

## What Changes

- `.agents/instructions/agent-config.instructions.md`, Sonar-Liste hinter `python:S5906`:
  - `python:S5754`: `except SystemExit`, `except BaseException` und blankes `except:` brauchen `raise` oder `sys.exit(…)`; Argparse-Fehler über eine `ArgumentParser`-Unterklasse mit `ValueError` in `error()` (Vorbild `Parser` in `reply_review_comment.py`).
  - `python:S6395`: keine nicht-einfangende Gruppe ohne Quantor außer um eine Alternative mit `|` (Vorbild `REPO` in `reply_review_comment.py`).
  - `python:S5899`: Helfer in direkten `unittest.TestCase`-Unterklassen, die von keiner Methode der Klasse aufgerufen werden, mit Präfix `test` oder `_` oder als Modulfunktion (Vorbild `logged_calls` in `tests/skills/test_githooks.py`).
- Punkt „Sonar-Gate“: höchstens 3 % Duplikation im neuen Code auch unter `scripts/**`, `.agents/**` und `tests/skills/**`; Helfer importieren statt kopieren (Vorbilder `scripts/release_guard.py`, `reply_review_comment.py`).
- Non-Goals: keine Änderung an Skripten, Tests oder `backend.instructions.md`; keine neue lokale Prüfung. Keine Breaking Changes.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Weitere Sonar-Befunde und Duplikationsgrenze für Agent-Skripte“. Die bestehenden Anforderungen „Python-Sonar-Regeln für Agent-Skripte“ und „Coverage-Gate und Testregeln für Agent-Skripte“ bleiben unverändert, weil sie erweitert über 500 Zeichen lägen.

## Impact

- `.agents/instructions/agent-config.instructions.md` (Sonar-Liste und „Sonar-Gate“).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED).
