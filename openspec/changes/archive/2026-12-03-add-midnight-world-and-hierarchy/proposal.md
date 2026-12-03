## Why

Nach dem Redesign „Graphit Signal“ (PR #467) findet sich der Besitzer schwer zurecht: Wichtiges sticht nicht hervor. Überschriften sind kleine Mono-Kennungen, Farbe trägt keine Bedeutung, und jeder Block sieht gleich aus. Der Dunkelmodus wirkt „traurig und ohne Leben“, weil Graphit graue Flächen, eine einzige Signalfarbe und einfarbige Makros vorschreibt. Die früh gezeigte Richtung „Mint auf Mitternacht“ mit farbiger Ernährungsanzeige fehlt als Theme. Ein Vergleich mit YAZIO, Hevy, Logr und einer weiteren Trainings-App zeigt, wie diese Apps Wichtiges hervorheben.

Der Besitzer hat am 3. Dezember 2026 entschieden (verbindlich):

1. Graphit bleibt Standard-Farbwelt; die gespeicherte Id `signal` bleibt, der Name wird „Graphit“, das Signal wird Limette statt Gelb. Gelb lebt als Kohlenhydrat-Farbe weiter.
2. Die neue Farbwelt „Mitternacht“ (Mitternachtsblau, Mint-Signal, Stil „Tiefe“) ersetzt „Mint“; gespeichertes `mint` lädt als `mitternacht`. Iris bleibt und wird Lavendel.
3. Ernährung in allen Welten: Kalorienbogen 270° mit „kcal übrig“ und farbige Makros (Protein blau, Kohlenhydrate gelb/amber, Fett pink) als Domänenfarben, nie als Aktion, Status oder Text.
4. Die Top 10 aus dem Vergleich, inklusive Ziel-Fortschritt mit Server und MCP aus einer gemeinsamen Fixture.
5. Bewusst nicht: Volt-Formen (Pillen, runde Haken, Archivo), Feed und Ränge, Auto-Pause, ein eigener Schalter für „Transparenz reduzieren“. Glow und Verlauf werden nur mit „Kontrast erhöhen“ flach.
6. Fest aus früheren Runden: erledigte Satz-Haken in Signalfarbe, keine automatische Pause, langes Drücken öffnet das Kontext-Sheet, Formen und Schrift bleiben Graphit (Geist, Geist Mono).

## What Changes

- **Farbwelten mit Familie und Stil:** `GainerColors` trägt zusätzlich `info`, die drei Makrofarben, die Tiefe-Rollen (Akzenttext, Kicker, erledigte Tönung, Auswahlfläche und -rahmen, Verlaufsanfang) und einen `GainerWorldStyle`. Widgets lesen nur Rollen, ausgeschaltete Merkmale tragen ihre neutrale Rückfallfarbe. Welten: Graphit (Limette, dunkel mit Akzenttext und getönten erledigten Sätzen, sonst flach), Mitternacht (Mint, Tiefe, eigene Flächen), Iris (Lavendel, flach). Bedeutungs-, Status- und Makrofarben sind in allen Welten gleich; Status kommt aus der Palette im Kontext.
- **Ernährung:** `GainerCalorieArc` in `GainerNutritionSummary` (ab Textgröße 1,3 die bisherige Leitskala), `GainerMacroBar` mit Farbmarke und Domänenfarbe, `GainerMacroDot` für Portionen.
- **Hierarchie:** Abschnittstitel in Geist statt Mono-Kennungen, Kennungen nur noch für Panelköpfe, Kicker und Anzeigefenster; `GainerNowPanel` mit Glow; leisere Aktionen in 500 und prominente Inhaltszeilen in 600; Auswahl als Fläche mit Rahmen statt Umkehrung.
- **Bereiche:** Übungseditor fragt beim Verlassen „Sichern“ wie die Kopftaste, Satzzeile mit Vorwerten als Entwurf, „Als Nächstes“ im Pausenfenster, Check-in-Zustand oben, „+“ je Mahlzeit, Zonenbalken im Cardio, Ziel-Fortschritt in Übersicht, Check-in und Ziel-Sheet.
- **Ziel-Fortschritt:** „noch X kg bis Y kg“, geschaffter Anteil und Bewertung (auf Kurs, zu langsam, falsche Richtung, erreicht, zu wenig Messungen) in App und MCP (`get_body_goals`, `get_overview`) nach derselben Rechnung über `contracts/fixtures/body-goal-progress.json`; kein neuer öffentlicher Endpunkt.
- **Native und Doku:** Widget-Farbe Limette, Widgets und Live Activity bleiben in Graphit; `ACCESSIBILITY.md` und `README.md` nennen die drei Welten.

Details: verbindliche Umsetzungs-Spec R5, in `design.md` zusammengefasst.

## Capabilities

### New Capabilities

### Modified Capabilities

- `app-design`
- `ai-connector`
- `overview`
- `body-tracking`
- `meal-tracking`
- `training-session`
- `rest-timer`
- `training-plans`
- `training-schedule`
- `cardio`
- `exercise-catalog`

## Impact

- App: `apps/mobile/lib/ui/core/theme/**`, `lib/ui/core/components/**`, `lib/domain/models/appearance/**` und die Bereiche Übersicht, Check-in, Essen, Training, Cardio, Mehr, Darstellung; Widget-Farbe in `ios/WidgetExtension`.
- Backend: Ziel-Fortschritt in den MCP-Tools `get_body_goals` und `get_overview`, gemeinsame Fixture `contracts/fixtures/body-goal-progress.json`.
- Tests: Erwartungsdatei `test/ui/core/theme/color_worlds_expected.json` (1:1 aus dem Prüfskript, 3.489 Regeln ohne Fehlschlag), Musterbogen je Welt, alle Goldens unter `test/ui` neu.
- Gespeicherte Darstellung: `mint` wird beim Laden zu `mitternacht`; keine Datenbank- oder Sync-Änderung.
