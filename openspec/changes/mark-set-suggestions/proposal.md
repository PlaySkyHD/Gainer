# Proposal

## Why

Im aktuellen Satz stehen Vorwerte halbfett in Textfarbe in den leeren Feldern und sehen damit wie eigene Eingaben aus (Issue #648). Das gilt auch für den nächsten Satz, während der Fokus noch im vorherigen erledigten Satz liegt. Trainierende sollen Vorschläge sofort erkennen und trotzdem schnell übernehmen können. `app-design` verlangt eine auch ohne Farbe erkennbare Unterscheidung.

## What Changes

- Jeder angezeigte Vorwert für Gewicht oder Wiederholungen steht unabhängig von aktuellem Satz und Fokus in Geist Mono Regular und Platzhalterfarbe; die kräftige Entwurfsdarstellung des aktuellen Satzes entfällt.
- Unter jedem Feld mit sichtbarem Vorwert steht die nicht interaktive Beschriftung „Vorschlag“ (Caption, Sekundärtext). Der Platz dafür bleibt in offenen Zeilen mit Vorwert reserviert, damit beim Tippen nichts springt.
- Vorschlagsanzeige und VoiceOver richten sich nach dem angezeigten Feldtext: „Vorwert 100, Vorschlag, noch nicht eingetragen“; ab der ersten eigenen Eingabe entfällt beides.
- Non-Goals: keine neuen Vorwertquellen, keine geänderten Erfassungs-, Übernahme- oder Beenden-Regeln, keine RIR-Vorschläge, keine Animationen, kein Redesign von Pausentimer oder Live Activity.
- Keine Breaking Changes, keine Security-Auswirkungen: rein lokale Darstellung ohne neue Daten.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities
- `training-session`: „Vorwerte als Platzhalter“ ersetzt den kräftigen Entwurf durch dezente Vorschläge; neue Anforderung „Vorschläge gekennzeichnet“ für Beschriftung, Ansage und stabiles Layout.

## Impact

- Mobile: `apps/mobile/lib/ui/features/training/set_row.dart` (`SetRow`, `_NumberInput`), Tests unter `apps/mobile/test/ui/training/` und betroffene Trainings-Goldens.
- Keine API-, Datenmodell-, Persistenz-, Sync- oder Backend-Änderung; kein MCP-Bedarf, weil keine neue Kennzahl oder Eingabe entsteht. Gehört zur privaten Kernjourney „Training erfassen“.
