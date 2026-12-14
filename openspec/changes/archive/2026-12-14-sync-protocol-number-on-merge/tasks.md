# Tasks

## 1. Sync-Instruction

- [x] 1.1 In `.agents/instructions/sync.instructions.md` direkt nach „Neue Sync-Ressource ⇒ Protokollversion erhöhen …“ die zwei Punkte aus #869 einfügen (Konstantengruppen mit Dateien und `CoreProtocolNumbersMatchTheContract`, Regel für neue Tests und Spec-Titel, `git grep`-Befehl mit Ziffern- und Zahlwortmuster ohne `-w`, Prüfregel); Prüfung: `git grep -n -e 'CoreProtocolNumbersMatchTheContract' -e 'Zahlwort N-1' -- .agents/instructions/sync.instructions.md` trifft beide Punkte.
- [x] 1.2 Befehl aus Punkt 2 mit N = 17 einmal gegen `e7fab4ec` ausführen (Dateien aus `e7fab4ec^2...e7fab4ec`, gesucht im Branch-Stand `e7fab4ec^1`) und die Trefferzahl festhalten; Prüfung: Treffer enthalten `UnderProtocolSeventeen`. Ergebnis: 167 Dateien, 50 Treffer, darunter `UnderProtocolSeventeen`, der Spec-Titel „Strecke der Einheit in Protokoll 17“, die Kommentare in `CardioSessionMutationHandler.cs:125` und `SyncClientApiTests.cs:258` sowie `ExpectedProtocolWindow`.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate sync-protocol-number-on-merge --strict`, `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive sync-protocol-number-on-merge -y`, danach `openspec validate --specs --strict`.
