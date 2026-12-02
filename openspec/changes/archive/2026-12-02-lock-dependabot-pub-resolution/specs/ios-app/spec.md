## ADDED Requirements

### Requirement: Gesperrte Dart-Abhängigkeiten in der CI

Die CI MUST Dart-Pakete gesperrt aus `pubspec.lock` auflösen. Nur der Dependabot-Lock-Workflow darf ohne Lock-Datei auflösen, um eine veraltete `pubspec.lock` neu zu schreiben; dieser Job MUST ohne Secrets laufen.

#### Scenario: Pakete gesperrt auflösen
- **GIVEN** ein CI-Job, der Flutter über die gemeinsame Action einrichtet
- **WHEN** er die Dart-Pakete auflöst
- **THEN** nutzt er `--enforce-lockfile`

#### Scenario: Dependabot-Update der Pub-Pakete
- **GIVEN** ein Dependabot-PR, dessen `pubspec.yaml` nicht zur `pubspec.lock` passt
- **WHEN** der Dependabot-Lock-Workflow läuft
- **THEN** löst nur dessen Job ohne Secrets ohne Lock-Datei auf und liefert die neu geschriebene `pubspec.lock` als Patch
