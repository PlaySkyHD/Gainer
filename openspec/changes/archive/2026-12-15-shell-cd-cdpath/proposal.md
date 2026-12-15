# Proposal

## Why

Mehrere Shell-Skripte ermitteln ihr Verzeichnis mit `cd` auf ein möglicherweise relatives Ziel, etwa `repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"`. Bei relativem Aufruf und exportiertem `CDPATH` sucht `cd` das Ziel zuerst in `CDPATH` und gibt es dann auf stdout aus: Der ermittelte Pfad hat zwei Zeilen oder zeigt auf ein fremdes Verzeichnis (#1057, aufgefallen in PR #1056; mit Bash 5.2.37 nachgestellt). shellcheck meldet das Muster nicht, und `shell.instructions.md` behandelt es nicht.

## What Changes

- Die acht betroffenen Stellen wechseln per `CDPATH='' cd -- …`: `scripts/check_tla.sh`, `scripts/check_shared_swift.sh`, `scripts/Test-BackupRestoreDrill.sh`, `scripts/Test-DeployReleasePreMigration.sh` (je `repo_root`), `apps/mobile/tool/screenshots.sh` (`self`, Wechsel ins App-Verzeichnis, `--out`) und `apps/mobile/tool/preview_goldens.sh` (Wechsel ins App-Verzeichnis).
- `.agents/instructions/shell.instructions.md` verlangt das Muster samt Grund; Vorbild `scripts/check_tla.sh`.
- `scripts/lint.sh` erhält den Check `cd-cdpath`: Jede Befehlsersetzung, die mit `cd` beginnt, ist ein Befund mit Datei und Zeile und lässt den Lauf mit Exit 1 enden.

Non-Goals: übriges Verhalten der Skripte, `cd` mit absolutem Ziel (`.githooks/*`, `git rev-parse --show-toplevel`, `mktemp -d`, Container-Pfade), eine Prüfung von `cd` außerhalb von Befehlsersetzungen (Fehlalarme bei absoluten Zielen; die Instruction deckt diese Fälle ab). Keine Breaking Changes: Ohne `CDPATH` verhalten sich die Skripte wie bisher. Security: Ein Skript kann über ein vorgeschaltetes Verzeichnis nicht mehr auf fremden Code gelenkt werden. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent- und Entwicklerwerkzeuge, nicht die Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung für `CDPATH=''` in der Shell-Instruction und den Lint-Check.

## Impact

Die sechs Skripte oben, `.agents/instructions/shell.instructions.md`, `scripts/lint.sh`, `tests/skills/test_lint_script.py`.
