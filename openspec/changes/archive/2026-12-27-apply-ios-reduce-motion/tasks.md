# Tasks

## 1. Einstellung aus iOS übernehmen

- [x] 1.1 `disableAnimations` in `app.dart` aus `reduceMotion` ableiten, auch beim Umschalten. Prüfung: `test/ui/core/app_appearance_test.dart` (an, aus, an; Eingabe und Fokus bleiben), vorher rot.
- [x] 1.2 `exercise_drawing_view.dart` liest nur noch `MediaQuery`. Prüfung: `test/ui/training/exercise_drawing_test.dart`.

## 2. Größenwechsel und Kalender

- [x] 2.1 Baustein `GainerAnimatedSize` und Umstellung der acht Stellen. Prüfung: `test/ui/core/components/gainer_animated_size_test.dart` (Sprung, Gleiten, Umschalten mit Textfeld).
- [x] 2.2 Der Pfeil neben dem Monatsnamen springt bei reduzierter Bewegung. Prüfung: Kalendertest, vorher rot.

## 3. Prüfregel

- [x] 3.1 Regel `animated_size` in `lints.dart` und Ergänzung in `mobile.instructions.md`. Prüfung: `tools/dart-complexity/test/lints_test.dart`; `dart tools/dart-complexity/lints.dart apps/mobile` ohne Verstoß.

## 4. Abschluss

- [x] 4.1 Analyzer, Format, betroffene Flutter-Tests und Goldens unverändert grün; `openspec validate apply-ios-reduce-motion --strict` grün.
