## ADDED Requirements

### Requirement: AnimatedSize nur über GainerAnimatedSize

`tools/dart-complexity/lints.dart` SHALL jede Verwendung von `AnimatedSize` in `apps/mobile/lib` außerhalb von `gainer_animated_size.dart` als `animated_size` mit Datei und Zeile melden und `GainerAnimatedSize` als Abhilfe nennen.

#### Scenario: AnimatedSize in einem Screen
- **GIVEN** eine Datei unter `apps/mobile/lib/ui/features` verwendet `AnimatedSize`
- **WHEN** `dart tools/dart-complexity/lints.dart apps/mobile` läuft
- **THEN** meldet es `animated_size` mit Datei und Zeile, nennt `GainerAnimatedSize` und endet mit Exit 1
