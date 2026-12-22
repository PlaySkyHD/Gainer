# Tasks

## 1. Startpläne

- [x] 1.1 Drei Programme als Konstanten. Prüfung: `test/domain/training/starter_plans_test.dart` (Katalog-IDs und Namen).
- [x] 1.2 `commitMutations` und `adoptStarterPlans`. Prüfung: `test/data/training/adopt_starter_plans_test.dart` (Pläne, Sätze und Reihenfolge je Programm, `validateTrainingPlan` in der Übernahme, Fehler beim zweiten Plan und beim Rhythmus, vorhandener und gelöschter Rhythmus, offline, fehlender Katalog, Reihenfolge der Outbox, Doppelaufruf).

## 2. Seite „Startplan wählen“

- [x] 2.1 Seite mit Auswahl, Vorschau und Übernahme, Einstiege unter „Pläne“. Prüfung: `test/ui/training/starter_plans_screen_test.dart` (Doppeltipp, Fehler, ohne Katalog, vorhandener Rhythmus, 320 pt bei Textgröße 2, VoiceOver, Golden).

## 3. Karte „Erste Schritte“

- [x] 3.1 Merker und Entscheidung nach dem ersten Pull. Prüfung: `test/data/onboarding/first_steps_test.dart` (leeres und bestehendes Konto, Neustart, fehlschlagendes Speichern) und `test/data/services/mobile_auth_controller_test.dart` (Entscheidung vor dem Gewicht aus Apple Health). Der Merker liegt in der Datenbank des Kontos, daher sind Konten unabhängig.
- [x] 3.2 Karte, Haken, Wege und Hinweiskarte. Prüfung: `test/ui/calendar/first_steps_card_test.dart` (Haken aus Daten, ×, vierter Haken, Hinweiskarte, Wege, große Schrift, VoiceOver, Golden) und `test/ui/body/body_check_in_usability_test.dart` (Zieleditor auf Anfrage). Die Karte hat keine Signaltaste.
