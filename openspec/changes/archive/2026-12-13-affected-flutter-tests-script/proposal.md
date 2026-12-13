# Proposal

## Why

Die Mobile-Instructions beschreiben die Auswahl der lokal zu testenden Flutter-Ordner nur als Prosa: „Die Nutzer listet `grep -rl <Baustein> lib test`.“ Der Agent muss jede geänderte Datei einzeln greppen und die Treffer selbst zu Ordnern zusammenführen. In PR #911 (39 geänderte Dateien unter `apps/mobile/lib`) fiel dabei `test/ui/nutrition` heraus, obwohl `energy_calculator_sheet_test.dart` die geänderte `energy_calculator_labels.dart` direkt importiert. Folge: ein roter CI-Lauf, Diagnose aus dem Job-Log und ein Fix-Commit (#916).

## What Changes

- Neues Skript `scripts/affected_flutter_tests.py [--base <ref>]` (Standard `origin/main`): bestimmt aus dem Diff gegen die Merge-Basis (Commits, Index, ungestagte, ungetrackte und gelöschte Dateien unter `apps/mobile/lib` und `apps/mobile/test`) die betroffenen Testdateien und -ordner und gibt als letzte Zeile den fertigen Befehl `TZ=Europe/Berlin flutter test --reporter failures-only <pfade>` aus; außerhalb von x86-64-Linux zusätzlich `--exclude-tags golden`.
- Betroffen sind Tests, die eine geänderte Datei oder einen direkten Nutzer davon importieren (eine Ebene, wie die bisherige Regel), sowie geänderte Tests selbst. Eine Änderung unter `lib/ui/core/` ergibt `test/ui`, `test/mobile_shell_test.dart` und `test/data/services/mobile_auth_controller_test.dart` mit dem Hinweis auf `run_in_background`. Treffer unter `test/ui/training` erscheinen als einzelne Dateien.
- Tests unter `tests/skills/test_affected_flutter_tests.py`; das Skript kommt in `.coveragerc-skills`, damit der CI-Schritt „Python tests with coverage“ (`ci.yml`) es misst.
- `.agents/instructions/mobile.instructions.md`: Die Auswahl verweist auf das Skript statt auf `grep -rl`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Betroffene Flutter-Tests per Skript“.

## Impact

- Betroffen: `scripts/affected_flutter_tests.py` (neu), `tests/skills/test_affected_flutter_tests.py` (neu), `.coveragerc-skills`, `.agents/instructions/mobile.instructions.md`. Keine APIs, Datenmodelle oder Backend-Komponenten; reines Agentenwerkzeug, keine Produktfunktion und keine Kernjourney.
- Security: keine Auswirkung. Der Basis-Ref wird über stdin aufgelöst, nie als Git-Argument (Sonar `pythonsecurity:S8705`). Keine neue Dependency.
- Breaking Changes: keine.
- Non-Goals: keine Änderung an CI-Workflows oder `apps/mobile/tool/test_shard.py`; das Skript ersetzt nicht den Golden-Lauf bei UI-Änderungen (#811) und nicht die Zeitzonen-Regel als Text (#898); keine transitive Hülle über alle Ebenen und keine Analyzer-basierte Auflösung.
