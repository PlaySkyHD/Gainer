## ADDED Requirements

### Requirement: Mobile-Goldens ohne Uhr-Parameter
Die Datumshelfer in `apps/mobile/lib/ui/core/german_date_time.dart` SHALL ohne `today` mit `clock.now()` (`package:clock`) vergleichen. Die Golden-Uhr-Regel in `.agents/instructions/mobile.instructions.md` SHALL verlangen, dass ein Golden-Test, dessen Bausteine darüber ohne `today` formatieren, die Uhr mit `withClock(Clock.fixed(_goldenNow), () async { … })` im `testWidgets`-Körper festsetzt, und festhalten, dass es um die Deklarationen oder in `flutter_test_config.dart` nicht wirkt.

#### Scenario: Baustein ohne Uhr-Parameter
- **GIVEN** ein Golden-Test zeigt einen Baustein, der `formatGermanDate` ohne `today` aufruft
- **WHEN** der Agent die Mobile-Instruction liest
- **THEN** umschließt er den Testkörper mit `withClock(Clock.fixed(_goldenNow), …)`, und das Golden bleibt nach einem Jahreswechsel unverändert

#### Scenario: Zentrale Uhr im Test-Config
- **GIVEN** ein Agent will die Uhr für alle Golden-Tests in `flutter_test_config.dart` oder um `main()` festsetzen
- **WHEN** er die Mobile-Instruction liest
- **THEN** erfährt er, dass `withClock` dort nicht wirkt, und setzt die Uhr je Test im `testWidgets`-Körper

#### Scenario: App ohne Zone
- **GIVEN** die App läuft ohne `withClock`
- **WHEN** ein Baustein `formatGermanDate` ohne `today` aufruft
- **THEN** vergleicht der Helfer mit der Geräteuhr, und die Anzeige bleibt wie vor der Änderung
