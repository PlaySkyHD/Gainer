# Proposal

## Why

Seit dem 1. Januar 2027 scheitern vier Widget-Tests auf jedem PR mit Mobile-Tests und auf `main`, ohne dass sich Code geändert hat (#1379). Die Datumshelfer ergänzen außerhalb des laufenden Jahres die Jahreszahl und lesen ohne `today` die Uhr über `clock.now()`. Die Testdaten liegen fest im Oktober 2026, die Tests nutzen aber die echte Uhr. #883 hat das nur für Golden-Tests geregelt.

## What Changes

- `calendar_screen_test.dart`: Drei Tests, die Tagesbeschriftungen ohne Jahr erwarten, setzen die Uhr mit `withClock` auf `calendarNow`.
- `exercise_statistics_screen_test.dart`: Der Layout-Test der Kopfzeilen setzt die Uhr auf einen Mittag nach den Testdaten.
- `.agents/instructions/mobile.instructions.md`: Die Regel zu `withClock` gilt auch für Tests ohne Golden, deren Ergebnis von einer so formatierten Datumsangabe abhängt.

Non-Goals: kein Produktcode, keine Änderung an Tests, die grün bleiben, keine Referenz-PNGs, kein neues Layout der Kopfzeile.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; die Oberfläche bleibt unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Mobile-Tests mit Datumstext ohne echte Uhr“. Die Anforderung „Mobile-Goldens ohne Uhr-Parameter“ bleibt unverändert, weil ihr Text nahe an der Längengrenze liegt.

## Impact

`apps/mobile/test/ui/calendar/calendar_screen_test.dart`, `apps/mobile/test/ui/training/exercise_statistics_screen_test.dart` und `.agents/instructions/mobile.instructions.md`. Die Änderung macht die CI der Dependabot-PRs #1376 und #1378 wieder aussagekräftig.
