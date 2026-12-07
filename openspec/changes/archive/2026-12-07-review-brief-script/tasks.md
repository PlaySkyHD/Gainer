# Tasks

## 1. Skript und Test

- [x] 1.1 `tests/skills/test_review_brief.py` anlegen: Zuordnung gegen die echten `.agents/instructions/` (Diff mit `.agents/skills/x/SKILL.md` und `apps/mobile/lib/a.dart` trifft `agent-config`, `mobile`, `code-review`, `security`, nicht `backend`, `ios`, `sync`; `src/Gainer.Api/X.cs` und `src/a.cs` treffen `backend`), Ende-zu-Ende in einem temporären Repository (Diff-Zeile mit beiden SHAs, Pflicht zum Lesen jeder Datei am Head auch bei `--level low`, „fehlt (geprüft)“ für `AGENTS.md`, `--prior`-Inhalt im Brief), Exit 1 bei unbekannter Revision und bei `--prior` außerhalb von Arbeits- und Temp-Verzeichnis. Prüfung: Test zunächst rot.
- [x] 1.2 `.agents/skills/code-review/scripts/review_brief.py` gemäß Design umsetzen. Prüfung: Test aus 1.1 grün, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, `python3 .agents/skills/code-review/scripts/review_brief.py --base origin/main~1 --head origin/main --level medium` liefert einen Brief.

## 2. Skill und Registry

- [x] 2.1 `code-review/SKILL.md`: Schritt 4 nennt den Skriptaufruf, Schritt 6 die Folgerunde mit `--prior`, Frontmatter `direct_scripts` führt das Skript; danach `python3 scripts/check_skill_layers.py --write-registry`. Prüfung: `python3 scripts/check_skill_layers.py` grün.
