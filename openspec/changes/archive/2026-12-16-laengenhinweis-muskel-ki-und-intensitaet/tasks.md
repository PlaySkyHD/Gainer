# Tasks

## 1. Hinweis-Widget

- [x] 1.1 `GainerLengthHint` und `serverTextLength` in `apps/mobile/lib/ui/core/components/gainer_length_hint.dart` anlegen und in `components.dart` exportieren (unter 80 % leer, ab 80 % Sekundärfarbe, darüber `destructive` mit „bitte kürzen“, VoiceOver-Label, Umbruch bei großer Schrift)

## 2. Muskel-KI

- [x] 2.1 Regressionstest in `apps/mobile/test/ui/training/muscle_ai_test.dart`: 299 Buchstaben plus Emoji bleiben vollständig, „Antworten“ gesperrt, Hinweis „301 / 300, bitte kürzen“, keine Anfrage; 298 plus Emoji sendbar; kein Hinweis unter 240, Zähler ab 240; Textgröße 2 ohne Überlauf (vor dem Fix rot)
- [x] 2.2 `maxLength` entfernen, Feld mit `minLines: 1`, `maxLines: 4`, `textInputAction: TextInputAction.send`, Hinweis darunter, „Antworten“ und `onSubmitted` über der Grenze gesperrt

## 3. Cardio-Block

- [x] 3.1 Regressionstest in `apps/mobile/test/ui/training/plan_editor_cardio_test.dart`: 199 Buchstaben plus Emoji bleiben vollständig, „Fertig“ gesperrt, Hinweis „201 / 200, bitte kürzen“; 198 plus Emoji lässt „Fertig“ zu; kein Hinweis unter 160; Textgröße 2 ohne Überlauf (vor dem Fix rot)
- [x] 3.2 `maxLength` entfernen, Hinweis unter dem Feld, „Fertig“ über der Grenze gesperrt

## 4. Prüfung

- [x] 4.1 `flutter analyze` und `flutter test test/ui/training/` grün; `git grep -n "maxLength:"` in beiden Sheets ohne Treffer (lokal 674 Tests grün; einziger Fehler: Golden `workout_heart_rate_section_light.png` mit 2 px Hostabweichung auf arm64, ohne Bezug zum Diff, Beleg per CI)
- [x] 4.2 `openspec validate laengenhinweis-muskel-ki-und-intensitaet --strict` grün
