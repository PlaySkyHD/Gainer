# Tasks

## 1. Tests zuerst

- [x] 1.1 Fixtures `approved_german_pr852.md`, `approved_german_pr865.md`, `approved_german_pr866.md`, `approved_german_pr895.md` und `approved_german_pr929.md` unter `tests/skills/fixtures/gitar/` aus den echten Kommentaren ablegen (Rohtext über `gh api repos/PlaySkyHD/Gainer/issues/comments/<id> --jq .body`, nachgestellte Leerzeichen gekürzt); Nachweis: Dateien vorhanden, Text endet mit der jeweiligen Formel.
- [x] 1.2 In `tests/skills/test_pr_wait.py` Fixture-Test (jede Fixture `ready` mit Info `comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`), Tabellentest (elf Formeln in `APPROVED` statt „No issues found.“, je `subTest`, `ready`), erweiterten `test_qualified_clean_formulas_stay_action` (deutsche Formeln nach „Die Spalte fällt weg, aber “, „approved; no issues were found.“ nach „A column drops, but “, alle Trenner) und weitere Handlungsfälle (kleiner Satzanfang nach Punkt, weiterer Text nach Formel, „Mostly approved; …“) ergänzen; Nachweis: neue `ready`-Tests sind vor dem Fix rot, Handlungstests grün.

## 2. Umsetzung

- [x] 2.1 `CLEAN_REVIEW` samt Kommentar in `scripts/pr_wait.py` wie in Issue #854 („Lösung“) ersetzen; Nachweis: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` grün.
- [x] 2.2 `scripts/lint.sh` und Skill-Test-Coverage wie Job `lint` grün; `openspec validate pr-wait-german-gitar-formulas --strict` grün.

## Workflow follow-up

- Archivieren mit Sync nach `openspec/specs/agent-workflows/spec.md`, danach `openspec validate --specs --strict`.
