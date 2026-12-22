# Tasks

## 1. Startpläne

- [ ] 1.1 Drei Programme als Konstanten. Prüfung: `test/domain/training/starter_plans_test.dart` (Katalog-IDs und Namen, `validateTrainingPlan`, Pläne in Reihenfolge).
- [ ] 1.2 `commitMutations` und `adoptStarterPlans`. Prüfung: `test/data/training/adopt_starter_plans_test.dart` (Fehler beim zweiten Plan und beim Rhythmus, vorhandener und gelöschter Rhythmus, offline, fehlender Katalog, Reihenfolge der Outbox, Doppelaufruf).

## 2. Seite „Startplan wählen“

- [ ] 2.1 Seite mit Auswahl, Vorschau und Übernahme, Einstiege unter „Pläne“. Prüfung: `test/ui/training/starter_plans_screen_test.dart` (Doppeltipp, Fehler, ohne Katalog, vorhandener Rhythmus, 320 pt bei Textgröße 2, VoiceOver, Golden).

## 3. Karte „Erste Schritte“

- [ ] 3.1 Merker und Entscheidung nach dem ersten Pull. Prüfung: `test/data/onboarding/first_steps_test.dart` (leeres und bestehendes Konto, Neustart, zweites Konto, fehlschlagendes Speichern).
- [ ] 3.2 Karte, Haken, Wege und Hinweiskarte. Prüfung: `test/ui/calendar/first_steps_card_test.dart` (Haken aus Daten, ×, vierter Haken, Hinweiskarte, Zieleditor, eine Signaltaste, große Schrift, VoiceOver, Golden).
