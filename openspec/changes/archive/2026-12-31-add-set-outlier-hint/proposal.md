# Proposal: Rückfrage bei auffälligen Sätzen direkt im Training

## Why

Ein vertippter Satz (88 statt 8 Wiederholungen) verfälscht Volumen, Rekorde, Muskelvolumen und die nächste Empfehlung und fällt oft erst im Jahresrückblick auf. Der Hinweis zeigt den Tippfehler, solange der Nutzer noch am Gerät steht (#1334).

## What Changes

- Weicht ein erfasster Satz des laufenden Trainings nach der Regel „Auffällige Sätze“ (`year-review`) stark vom Üblichen ab, steht auf dem iPhone unter ihm der übliche Wert mit „Korrigieren“ und „Stimmt so“.
- „Stimmt so“ speichert dieselbe Bestätigung wie der Jahresrückblick; dieser fragt dann nicht erneut nach.
- Eine Übung mit offenem Hinweis klappt nicht zu.

**Non-Goals:** Dialoge, gesperrte Eingaben, automatische Korrekturen, andere Schwellen, Hinweise auf Uhr, Sperrbildschirm oder in beendeten Trainings, Prüfung von Zeit, Strecke, RIR, Cardio, Mobilität und MCP-Eingaben. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `training-session`: neue Anforderungen „Hinweis bei auffälligem Satz“, „Antwort auf den Hinweis“ und „Hinweis bei großer Schrift und VoiceOver“.

## Impact

- App: `set_outliers.dart`, `year_review_source.dart`, `ActiveWorkoutController`, Workout-ViewModel, Übungskarte und Trainingsscreen. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit und Datenschutz: keine neue Datenart und kein Empfänger. Die Bestätigung bleibt je Konto auf dem Gerät.
- MCP: kein Tool; Ausnahme 9 in `backend.instructions.md` nennt den Hinweis.
- Einordnung: private Kernjourney.
