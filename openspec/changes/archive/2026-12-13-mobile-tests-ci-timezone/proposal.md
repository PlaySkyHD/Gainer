# Proposal

## Why

Die CI führt die Flutter-Suite nur noch unter `TZ=Europe/Berlin` aus (`mobile.yml`, Job `flutter-tests`). Lokal läuft `flutter test` in der Zeitzone des Rechners, auf Agent-Rechnern oft UTC. Ein Datumsfehler um die Zeitumstellung zeigte sich in PR #894 deshalb erst in der CI und kostete einen weiteren Lauf (#898). Seit #916 gibt `scripts/affected_flutter_tests.py` seinen Befehl mit `TZ=Europe/Berlin` aus; für alle übrigen lokalen Läufe (einzelne Dateien, Goldens, `--reporter expanded`) fehlt die Regel.

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: neue Zeile direkt nach dem Befehlsüberblick. Lokale Flutter-Testläufe starten mit `TZ=Europe/Berlin`, der Zeitzone des CI-Jobs `flutter-tests`.
- Keine Änderungen an Workflows, Skripten oder Tests.

Non-Goals: Änderungen an `mobile.yml`, `goldens.yml` oder anderen Workflows; Korrektur bestehender zeitzonenabhängiger Tests; feste Uhr in Goldens (#883); ein Wrapper-Skript oder `flutter_test_config.dart`, die `TZ` setzen.

Security: keine Auswirkungen. Breaking Changes: keine. Phase: Agent-Umgebung, keine Produktfunktion.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Mobile-Tests lokal in der CI-Zeitzone“.

## Impact

- `.agents/instructions/mobile.instructions.md` (eine Zeile).
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen.
