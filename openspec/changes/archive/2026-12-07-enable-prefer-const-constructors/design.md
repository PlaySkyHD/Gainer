# Design

## Context

`flutter analyze --fatal-infos` läuft bereits lokal und in CI über `scripts/Verify-Mobile.ps1`. Gepinnt sind Flutter 3.47.7 / Dart 3.13.5 und `flutter_lints` 6.0.0, dessen Regelliste `prefer_const_constructors` nicht enthält.

## Goals / Non-Goals

**Goals:** Die Regel in der bestehenden Analyzer-Konfiguration aktivieren und den Bestand mechanisch bereinigen.

**Non-Goals:** Neue Prüfskripte, Ausnahmen oder Änderungen an Abhängigkeiten.

## Decisions

- **Regel direkt in `analysis_options.yaml`** statt eines eigenen Skripts oder einer Prosa-Regel: der vorhandene Analyzer-Aufruf deckt Sonar `dart:S7112` ab, ohne neuen CI-Schritt.
- **Bereinigung nur mit `dart fix --apply --code=prefer_const_constructors`**: mechanisch und verhaltensgleich, da nur `const` an bereits konstanten Konstruktoraufrufen ergänzt oder nach außen gezogen wird. Der Fix kann innere `const` redundant machen (`unnecessary_const` aus `flutter_lints`); diese werden von Hand entfernt. Anschließend `dart format`.
- **Nebenwirkung von `dart fix` verwerfen:** Unter Dart 3.13.5 ergänzte `dart fix --apply --code=prefer_const_constructors` zusätzlich `meta: any` in `pubspec.yaml` (Fix für `missing_dependency`). Diese Änderung gehört nicht zum Auftrag und wird zurückgenommen; Abhängigkeiten bleiben unverändert.

## Risks / Trade-offs

- [Kanonisierte Instanzen ändern Identität] → Betroffen sind nur unveränderliche Widgets, Werte und Schlüssel in Tests; Gleichheit und Darstellung bleiben gleich. Unveränderte Golden-PNGs und die CI-Suite belegen das.
- [Künftige Flutter-Updates finden neue Stellen] → gewollt; der Analyzer meldet sie vor dem Push.
