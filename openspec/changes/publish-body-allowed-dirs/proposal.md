# Proposal

## Why

Im Refinement von #725, #727 und #732 lehnte `publish_issue_body.py` alle drei Entwürfe ab, weil sie unter einem festen `/tmp/…` lagen, während `TMPDIR` auf ein anderes Verzeichnis zeigte. Die Meldung nannte die erlaubten Verzeichnisse nicht, und Schritt 7 der Refinement-Anleitung erwähnt `TMPDIR` nicht. Das kostete einen Fehlversuch und eine Diagnose (Issue #734).

## What Changes

- `.agents/skills/refinement/scripts/publish_issue_body.py`: Die Meldung bei abgelehntem Pfad nennt die erlaubten Basisverzeichnisse in fester Reihenfolge (Arbeitsverzeichnis, dann Temp-Verzeichnis, ohne Doppelte). Der Anfang der Meldung bleibt gleich.
- `.agents/skills/refinement/SKILL.md`, Schritt 7: „(etwa per `mktemp`)“ wird zu einem Hinweis auf `mktemp -d` ohne Pfad, der `TMPDIR` folgt; ein fester Pfad wie `/tmp/…` kann außerhalb liegen.
- `tests/skills/test_publish_issue_body.py`: Der bestehende Ablehnungstest nutzt zwei verschiedene Verzeichnisse und prüft, dass beide in der Meldung stehen.

Non-Goals: keine Änderung der erlaubten Verzeichnisse, kein zusätzliches `/tmp`, kein automatisches Kopieren abgelehnter Dateien, keine Änderung an `scripts/stage_changed_goldens.py` oder anderen Skripten mit eigener Pfadprüfung.

Security-Auswirkungen: keine; die Pfadprüfung (Sonar S8707) bleibt unverändert, die Meldung nennt nur lokale Verzeichnisnamen. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Werkzeuge, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung, dass ein abgelehnter Entwurfspfad die erlaubten Verzeichnisse nennt und die Anleitung `mktemp -d` ohne Pfad empfiehlt.

## Impact

Betroffen sind nur das Veröffentlichungsskript des Refinements, dessen Test und Schritt 7 von `refinement/SKILL.md`. Laufzeit der App, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
