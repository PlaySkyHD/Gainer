## ADDED Requirements

### Requirement: Mobile-Goldens mit fester Uhr
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ direkt nach dem Plattform-Punkt der Goldens verlangen, dass Golden-Tests nie mit der echten Uhr rendern: Jeder Baustein mit Uhr-Parameter (`clock`, `now`, `today`) erhält im Golden-Test denselben festen Zeitpunkt, mittags. Die Regel SHALL `test/ui/body/health_review_screen_test.dart` als Beispiel nennen und darf der Plattformregel in `apps/mobile/README.md` nicht widersprechen.

#### Scenario: Golden-Test für einen Screen mit Uhr-Parameter
- **GIVEN** ein Agent schreibt einen Golden-Test für einen Screen, dessen Screen, ViewModel, Repository oder Coordinator einen Parameter `clock`, `now` oder `today` hat
- **WHEN** er die Mobile-Instruction liest
- **THEN** übergibt er allen diesen Bausteinen denselben festen Zeitpunkt, mittags, und das Golden bleibt nach einem Datumswechsel ohne Codeänderung gleich

#### Scenario: Fake-Uhr von testWidgets
- **GIVEN** ein Agent liest die Punkte zur Fake-Uhr von `testWidgets` (`pumpAndSettle`, `runAsync`)
- **WHEN** er die neue Golden-Regel daneben anwendet
- **THEN** widersprechen sich beide nicht, weil die Golden-Regel nur das angezeigte Datum betrifft
