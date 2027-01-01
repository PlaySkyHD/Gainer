## ADDED Requirements

### Requirement: Mobile-Tests mit Datumstext ohne echte Uhr
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ verlangen, dass auch ein Widget-Test ohne Golden die Uhr mit `withClock(Clock.fixed(…), () async { … })` im `testWidgets`-Körper festsetzt, wenn sein Ergebnis (Text, VoiceOver-Beschriftung oder Layout) von einer Datumsangabe abhängt, die ein Baustein über `german_date_time.dart` ohne `today` formatiert. Der Zeitpunkt SHALL zu den festen Testdaten passen.

#### Scenario: Tagesbeschriftung ohne Jahr
- **GIVEN** ein Widget-Test mit Testdaten aus dem Oktober 2026 erwartet „Dienstag, 20. Oktober“
- **WHEN** er nach dem Jahreswechsel läuft
- **THEN** ist die Uhr im Testkörper auf einen Zeitpunkt im Jahr der Testdaten gesetzt, und der Test bleibt ohne Codeänderung grün

#### Scenario: Layout mit Datumsangabe
- **GIVEN** ein Widget-Test prüft, dass eine Zeile mit Datum bei großer Schrift nicht überläuft
- **WHEN** der Agent die Mobile-Instruction liest
- **THEN** setzt er die Uhr fest, damit die Länge der Datumsangabe nicht vom Testdatum abhängt
