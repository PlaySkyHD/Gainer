## MODIFIED Requirements

### Requirement: Satzlabel übernimmt Vorwerte

Das Statusfeld rechts in der Satzzeile SHALL eine Trefferfläche von 52 × 52 pt haben und nur dann tippbar sein, wenn der angezeigte Platzhalter (Vorwert oder Vorschlag) mindestens ein leeres Feld des Satzes füllen würde oder der Satz durch Tippen vollständig ist („Haken schließt getippten Satz ab“); sonst ist er für VoiceOver nur Anzeige. Die Übernahme SHALL genau die angezeigten Platzhalter speichern und mit leichter Haptik und der Ansage „Vorwert für Satz n übernommen“ bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver das Statusfeld erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

#### Scenario: Vorschlag übernehmen
- **GIVEN** Satz 1 zeigt den Vorschlag 92,5 × 6, die letzte Einheit war 90 kg × 12
- **WHEN** der Nutzer auf das Statusfeld tippt
- **THEN** speichert Satz 1 92,5 kg und 6 Wiederholungen

## ADDED Requirements

### Requirement: Haken schließt getippten Satz ab

Hat eine laufende Tastatureingabe einen Satz vollständig gemacht und würde kein angezeigter Platzhalter ein leeres Feld füllen, SHALL ein Tipp auf sein Statusfeld das Feld verlassen und den Satz wie ein Feldwechsel erfassen: genau einmal Haptik, Ansage, Haken, Tönung und Pausenvorwahl. VoiceOver MUST das Statusfeld dann als Taste „Satz n, abhaken“ lesen. Ein zweiter Tipp innerhalb von 500 ms öffnet den Satz nicht wieder.

#### Scenario: Abhaken ohne Zeilenwechsel
- **GIVEN** Satz 1 hat keinen Vorwert, der Nutzer tippt 50 ins Kg-Feld und 8 ins Wdh.-Feld und bleibt im Wdh.-Feld
- **WHEN** er auf das Statusfeld von Satz 1 tippt
- **THEN** ist Satz 1 mit 50 kg × 8 erfasst, kein Feld hat den Fokus, die Tastatur ist geschlossen und die Rückmeldung kommt genau einmal

#### Scenario: Platzhalter im leeren Feld hat Vorrang
- **GIVEN** Klimmzüge mit optionalem Zusatzgewicht, Satz 1 zeigt den Vorwert 10 kg × 8, der Nutzer tippt 10 ins Wdh.-Feld und bleibt dort
- **WHEN** er auf das Statusfeld tippt
- **THEN** übernimmt Satz 1 die 10 kg aus dem Platzhalter und ist mit 10 kg × 10 erfasst
