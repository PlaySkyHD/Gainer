## Why

Nach dem Redesign „Graphit Signal“ (PR #467) findet sich der Besitzer schwer zurecht: Wichtiges sticht nicht hervor. Überschriften sind kleine Mono-Kennungen, Farbe trägt keine Bedeutung, und jeder Block sieht gleich aus. Der Dunkelmodus wirkt „traurig und ohne Leben“, weil Graphit graue Flächen, eine einzige Signalfarbe und einfarbige Makros vorschreibt. Die früh gezeigte Richtung „Mint auf Mitternacht“ mit farbiger Ernährungsanzeige fehlt als Theme. Ein Vergleich mit YAZIO, Hevy, Logr und einer weiteren Trainings-App zeigt, wie diese Apps Wichtiges hervorheben.

## What Changes

- Farbwelten tragen eigene Flächen und einen Stil. Graphit bleibt Standard, das Signal wird Limette statt Gelb. Die neue Welt „Mitternacht“ (Mint auf Mitternachtsblau, mit Tiefe) ersetzt „Mint“. Iris wird Lavendel.
- Ernährung in allen Welten: Kalorienbogen mit „kcal übrig“ und farbige Makros (Protein, Kohlenhydrate, Fett) mit Namen und Werten.
- Hierarchie: Abschnittstitel in Geist statt Mono-Kennungen, Jetzt-Panel, leisere Aktionen, Auswahl mit Rahmen, Satzzeile mit Vorwerten als Entwurf, „Als Nächstes“ im Pausenfenster, Check-in-Zustand oben, Zonenbalken im Cardio.
- Ziel-Fortschritt („noch X kg bis Y kg“, Anteil, „auf Kurs“) in App und MCP mit gemeinsamer Fixture.

Details: verbindliche Umsetzungs-Spec R5 (in `design.md` zusammengefasst).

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

## Impact

- App: `apps/mobile/lib/ui/core/theme/**`, `lib/ui/core/components/**` und die Bereiche Übersicht, Check-in, Essen, Training, Cardio, Mehr, Darstellung; Widget-Farbe in `ios/WidgetExtension`.
- Backend: Ziel-Fortschritt in den MCP-Tools `get_body_goals` und `get_overview`, gemeinsame Fixture `contracts/fixtures/body-goal-progress.json`.
