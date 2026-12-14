# Tasks

## 1. Regel in pr-delivery

- [x] 1.1 In `.agents/skills/pr-delivery/SKILL.md` Schritt 5 direkt nach „Höchstens ein Rerun je Fehler, Regel in [merge-gate.md](references/merge-gate.md).“ die NU1901–NU1904-Regel einfügen (Bedingung auf `Directory.Packages.props`/`packages.lock.json`, Jobs „Backend build and test“ und „Container images“ als Beispiele, nicht anheben und nicht neu starten, zuerst origin/main prüfen und integrieren, offenen Fix-PR suchen, Blocker mit Advisory-ID, Paket und behobener Version, Neuprüfung am neuen Head); Prüfung: `git grep -n 'NU1901' -- .agents/skills/pr-delivery/SKILL.md` trifft Schritt 5, Simulator-Regel und Rerun-Satz unverändert (`git diff`).
- [x] 1.2 Job-Namen und Restore-Aufrufe stimmen mit dem aktuellen Stand überein; Prüfung: `git grep -n -e 'name: Backend build and test' -e 'name: Container images' -- .github/workflows/ci.yml` und `git grep -n 'locked-mode' -- .github/workflows/ci.yml deploy/` treffen.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate nuget-advisory-pr-delivery --strict`, `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive nuget-advisory-pr-delivery -y`, danach `openspec validate --specs --strict`.
