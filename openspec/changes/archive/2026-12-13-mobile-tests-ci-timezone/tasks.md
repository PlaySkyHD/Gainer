# Tasks

## 1. Mobile-Instructions

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, direkt nach der Zeile mit `flutter analyze`, `flutter test --reporter failures-only <ordner>` die Regel zu `TZ=Europe/Berlin` mit Verweis auf `mobile.yml` (Job `flutter-tests`) einfügen. Prüfung: `git grep -n 'TZ=Europe/Berlin flutter test' -- .agents/instructions/mobile.instructions.md` trifft die neue Zeile direkt nach dem Befehlsüberblick.

## 2. Abgleich

- [x] 2.1 Regel nicht doppelt: `git grep -n 'TZ=Europe/Berlin' -- .agents .claude AGENTS.md CLAUDE.md` trifft nur `mobile.instructions.md`; `git grep -n 'sonar-app' -- .agents` ist leer.
- [x] 2.2 `openspec validate mobile-tests-ci-timezone --strict` grün; Skill-Layer-Check und Skill-Tests grün.
