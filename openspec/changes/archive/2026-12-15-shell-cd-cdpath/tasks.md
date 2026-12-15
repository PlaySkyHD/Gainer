# Tasks

## 1. Skripte

- [x] 1.1 `repo_root` in `scripts/check_tla.sh`, `scripts/check_shared_swift.sh`, `scripts/Test-BackupRestoreDrill.sh` und `scripts/Test-DeployReleasePreMigration.sh` per `CDPATH='' cd --` ermitteln; Nachstellung mit Köder-Verzeichnis unter `CDPATH` liefert vor dem Fix den fremden Pfad, danach die eigene Wurzel.
- [x] 1.2 `apps/mobile/tool/screenshots.sh` (`self`, Wechsel ins App-Verzeichnis, `--out`) und `apps/mobile/tool/preview_goldens.sh` auf `CDPATH='' cd --` umstellen; `bash -n` grün, Akzeptanz-Greps aus #1057 ohne Treffer.

## 2. Regel und Lint-Check

- [x] 2.1 `.agents/instructions/shell.instructions.md`: Regel samt Grund und Vorbild `scripts/check_tla.sh`.
- [x] 2.2 Check `cd-cdpath` in `scripts/lint.sh`; Tests in `tests/skills/test_lint_script.py` für Befund (Exit 1, Datei:Zeile, Label; einzeilig, mehrzeilig nach `$(` auch über Kommentar- und Leerzeilen, Backticks) und bestandene `CDPATH=''`-Form samt Kommentarzeile, rot vor dem Check.
- [x] 2.3 `scripts/lint.sh`, Skill-Tests mit Coverage und `openspec validate shell-cd-cdpath --strict` grün.
