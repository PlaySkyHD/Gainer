# Proposal

## Why

Im Koffein-Sheet zeigt das Wischen zwischen Tagen zwei getrennte Diagramme: Die Kurve bricht am Seitenrand ab, jede Seite hat eine eigene Y-Skala, und nach dem Loslassen rastet die Ansicht auf ganze Perioden ein. Ein Ausschnitt über Mitternacht (z. B. 15:00 bis 15:00) lässt sich nicht anzeigen. Der Nutzer will in allen Zoomstufen einen durchgehenden Zeitstreifen, den man frei und mit Schwung wischt (#774, Entscheidungen N1–N7 vom 08.12.2026). Das ersetzt die Entscheidung E10 aus #752.

## What Changes

- Der Koffeinverlauf ist in Tag, Woche und Monat ein durchgehender, frei wischbarer Streifen mit iOS-Schwung ohne Einrasten; nur an den Verlaufsgrenzen federt er zurück.
- Ausschnitt: Tag 24 h (bis Schlafenszeit + 1 h, wenn sie nach Mitternacht liegt), Woche 7 × 24 h, Monat 30 × 24 h.
- Feste Y-Achse links; die Skala passt sich nach dem Ausrollen in 250 ms an den sichtbaren Ausschnitt an.
- Titel: in „Tag“ der Tag in der Bildmitte, in Woche/Monat die gezählten Tage (Mittag im Ausschnitt). Kennzahlen rechnen über diese 7 bzw. 30 Tage.
- „Zu …“, Zoomwechsel mit gleicher Mitte und VoiceOver-Schritte (eine Ausschnittslänge) auf den Ausschnitt umgestellt.
- Mobile: `CaffeinePeriod` wird durch das Ausschnitt-Modell `CaffeineWindow` ersetzt; `CaffeineHistoryViewModel`, `caffeineChartData`, Painter, Titel-/Label-Funktionen, Kennzahlen-Überschrift und `_PeriodPages` → `_TimelineStrip`.

Breaking Changes: keine (keine API, keine Daten). Non-Goals: Rechenregel, Fixtures, Backend, MCP, neue Zoomstufen, freier Zoom, Zahlen und Hinweise oben im Sheet. Security: reine Darstellung eigener Daten; keine neuen Daten, Endpunkte oder Empfänger. Gehört zur privaten Kernjourney (Ernährungstag).

## Capabilities

### New Capabilities

### Modified Capabilities
- `meal-tracking`: „Koffeinverlauf über mehrere Tage“ und „Linien und Zugänglichkeit des Koffeinverlaufs“ werden durch Anforderungen zum durchgehenden Ausschnitt ersetzt; „Koffein-Kennzahlen“ rechnen über die gezählten Tage des Ausschnitts.

## Impact

- `apps/mobile/lib/domain/models/nutrition/caffeine_period.dart` (ersetzt durch `caffeine_window.dart`)
- `apps/mobile/lib/ui/features/nutrition/caffeine_history_view_model.dart`, `caffeine_history_chart.dart`, `caffeine_curve_chart.dart`, `caffeine_metrics_section.dart`
- Tests: `test/domain/nutrition/caffeine_window_test.dart`, `test/ui/nutrition/caffeine_history_test.dart`, `test/ui/nutrition/nutrition_caffeine_golden_test.dart` samt Goldens
- Backend, API, MCP-Tools und Datenmodelle: unverändert (`get_caffeine_timeline` deckt jeden 7- bzw. 30-Tage-Ausschnitt bereits ab)
