## 1. Guard

- [x] 1.1 In `tests/skills/test_release_guard.py` Tests für `POST git/refs` mit 403 und mit 404 ergänzen (Exit 1, Hinweis in der Ausgabe, kein PATCH) sowie für 502 (allgemeine Meldung ohne Hinweis). Vor dem Fix rot beobachten.
- [x] 1.2 `scripts/release_guard.py`: 403 oder 404 beim Anlegen des Tags in eine `GuardError` mit Ursache, Weg und angehängtem Originalfehler übersetzen, mit dem festen Erkennungstext als Konstante. Tests grün.

## 2. Workflow

- [x] 2.1 `.github/workflows/release.yml`, Job `validate`: einen Schritt ergänzen, der bei `git diff --quiet "$SHA" origin/main -- .github/workflows/` mit Abweichung `::warning::` ausgibt und nie abbricht. Prüfung: `scripts/lint.sh` (actionlint, zizmor), das Verhalten belegt der nächste Release-Lauf (Nachweis nach Merge in #1135).

## 3. Skill und Runbook

- [x] 3.1 `.agents/skills/release/SKILL.md` Schritt 7: den Weg mit Tag-Prüfung, Scope-Prüfung, Anlegen nur für die zugestimmte Version und SHA, Rücklesen, `gh run rerun <run-id> --job <job-id>` und Abbruch bei einem Tag auf einer anderen SHA ergänzen.
- [x] 3.2 `deploy/RUNBOOK.md`, Abschnitt „Release“: Ursache, Warnung aus `validate` und den Weg von Hand ergänzen. Prüfung: `git grep -n 'GITHUB_TOKEN may not create the tag' -- scripts .agents deploy` trifft Guard und Skill.

## 4. Abschluss

- [x] 4.1 `scripts/lint.sh` und `python3 -m unittest tests.skills.test_release_guard` grün, `tools/openspec/openspec.sh validate release-tag-workflow-diff --strict` grün.
