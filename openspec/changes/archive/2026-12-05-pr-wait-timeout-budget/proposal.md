# Proposal

## Why

`scripts/pr_wait.py` hält `--timeout` nicht ein: Nach jedem ausstehenden Snapshot und nach jedem Lesefehler schläft `watch()` ein volles `--interval`, nur der erfolgreiche Lesepfad prüft die Deadline. Ein Vordergrundlauf mit `--timeout 9 --interval 60` überschritt deshalb in #662 die Werkzeuggrenze (Issue #690).

## What Changes

- `watch()` kappt beide Pausen auf die Restzeit bis zur Deadline (`min(interval, max(0, restzeit))`), schläft nie negativ und nach Ablauf nicht mehr.
- Der Snapshot nach einer gekappten Pause oder ein Snapshot, während dessen die Deadline abläuft, ist der Abschluss: pending → Exit 3, frisches ready/merged → Exit 0, Handlung → Exit 1, Lesefehler → Exit 2. Danach kein weiterer Versuch.
- Im Lesefehlerpfad beendet die erreichte Deadline den Lauf mit der bestehenden „not readable“-Diagnose (Exit 2), auch wenn `MAX_FAILED_POLLS` noch nicht erreicht ist.
- Modul-Docstring, `--timeout`-Hilfe und die Skilltexte `watch-pull-request` (Vordergrundweg) und `babysit-pr` beschreiben das Budget: Restschlaf gekappt, höchstens ein abschließender Snapshotversuch mit variabler Netzwerkdauer, keine feste Sekundengarantie.
- Keine Änderung an CLI-Defaults, Einheiten, `--once`, Cursorformat, Snapshot-Lesen, Klassifizierung oder Exitcode-Zuordnung. Nicht breaking.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „PR-Wartefallback ohne T3“ erhält den Zeitvertrag für `--timeout` und Szenarien für Pausenkappung, langsamen Abschlusssnapshot und Lesefehler an der Deadline.

## Impact

- Code: `scripts/pr_wait.py` (`watch()`, Docstring, `--timeout`-Hilfe); Tests: `tests/skills/test_pr_wait.py` (`CommandTests` mit Fake-Uhr).
- Skills: `.agents/skills/watch-pull-request/SKILL.md`, `.agents/skills/babysit-pr/SKILL.md`.
- Keine APIs, Datenmodelle, Backend-Komponenten oder Produktdaten betroffen; Agent-Werkzeug außerhalb der Kernjourney.
- Security: keine Auswirkung; keine neuen Netzwerkaufrufe, Prozesse oder Dependencies.
- Non-Goals: harter Gesamt-Timeout für HTTP-Aufrufe, asynchrones Watch-System, T3-Watcher, andere CLI-Einheiten/Defaults.
