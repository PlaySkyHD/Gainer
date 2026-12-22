# Proposal

## Why

Gainer weiß, dass eine Übung einen Deload braucht, die Nacht kurz war oder ein Training ausgefallen ist. Diese Hinweise stehen in der Trainingsanalyse, im Kalender oder erst im laufenden Training; die Übersicht sagt dazu nichts (#1151). Künftig zeigt sie höchstens einen begründeten Hinweis, der heute zählt. Teil der privaten Kernjourney (Training).

## What Changes

- Neue Karte „HEUTE WICHTIG“ direkt unter dem Trainingspanel von heute mit genau einem Hinweis in fester Rangfolge: Deload, kurze Nacht, nachholbares verpasstes Training, Stagnation.
- Eine Aktion als Textzeile (Analyse oder Tagesaktionen), keine Signaltaste.
- × blendet alle Tageshinweise bis zum nächsten lokalen Tag aus, je Gerät und Konto.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `overview`: neue Anforderungen „Karte Heute wichtig“ und „Tageshinweis ausblenden“.

## Impact

- App: neue Dateien `day_hint.dart` (Domäne), `day_hint_source.dart` (Daten), `day_hint_view_model.dart` und `day_hint_card.dart` (Oberfläche); Einbau in `calendar_screen.dart` und `calendar_day_view.dart`.
- Backend, API, Sync, Datenmodell, MCP: keine Änderung. Empfehlung und Schlafbremse liefert `get_training_analysis`, verpasste Trainings `get_training_schedule`.
- Security und Datenschutz: gleiche Daten auf demselben Gerät, dazu ein lokaler Merker im Speicher des Kontos.
- Keine Breaking Changes.

### Non-Goals

- Neue Empfehlungen, Schwellen oder Berechnungen, KI-Texte, Ernährungs- oder Cardio-Hinweise.
- Automatische Änderung von Plan, Gewicht oder Rhythmus; Autoregulation (#890).
- Mitteilungen (#1152), mehrere Hinweise gleichzeitig, Liste früherer Hinweise.
