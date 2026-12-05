## MODIFIED Requirements

### Requirement: Vorwerte als Platzhalter

Leere Gewichts- und Wiederholungsfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle als Vorschlag zeigen, in jedem offenen Satz unabhängig von aktuellem Satz und Fokus in Geist Mono Regular und Platzhalterfarbe; unter dem aktuellen Satz steht „zuletzt 95 × 8“. Vorwerte MUST NOT gespeichert werden, bis der Nutzer sie einträgt, den Haken tippt oder sie beim Beenden übernimmt; „Ohne Werte beenden“ verwirft sie.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigt Satz 1 die Vorschläge 100 × 8 und Satz 2 die Vorschläge 100 × 7, beide normal in Platzhalterfarbe, unter Satz 1 steht „zuletzt 100 × 8“, und die gespeicherten Werte beider Sätze bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** der aktuelle Satz zeigt die Vorschläge 100 × 8
- **WHEN** der Nutzer auf das Statusfeld rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert, und der nächste offene Satz wird zum aktuellen Satz, dessen Vorschläge weiterhin normal in Platzhalterfarbe stehen

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer, es steht kein „zuletzt …“ und kein „Vorschlag“ darunter und das Statusfeld ist nicht tippbar

#### Scenario: Beenden verwirft den Entwurf
- **GIVEN** der einzige offene Satz zeigt die Vorschläge 95 × 8 und nichts ist eingetragen
- **WHEN** der Nutzer „Beenden“ und im Fehlwerte-Dialog „Ohne Werte beenden“ tippt
- **THEN** zählt der Dialog den Satz mit „1 Satz ist noch offen.“, und nach dem Beenden bleiben Gewicht und Wiederholungen des Satzes leer

## ADDED Requirements

### Requirement: Vorschläge gekennzeichnet

Unter jedem Gewichts- oder Wiederholungsfeld, dessen angezeigter Text leer ist und das einen Vorwert zeigt, SHALL die nicht interaktive Beschriftung „Vorschlag“ in Caption und Sekundärtext stehen. VoiceOver MUST dieses Feld als „Vorwert <Wert>, Vorschlag, noch nicht eingetragen“ ansagen, ohne die Beschriftung zusätzlich vorzulesen. Ab dem ersten eigenen Zeichen entfallen Beschriftung und Ansage für dieses Feld; der Platz der Beschriftung bleibt reserviert, solange die Zeile offen ist.

#### Scenario: Gemischte Zeile
- **GIVEN** Satz 1 zeigt die Vorschläge 100 × 8
- **WHEN** der Nutzer ins Gewichtsfeld „1“ tippt
- **THEN** steht „Vorschlag“ nur noch unter dem Wiederholungsfeld, VoiceOver nennt für das Gewicht keinen Vorwert mehr, und die Zeile behält ihre Höhe

#### Scenario: Fokus im vorherigen Satz
- **GIVEN** Satz 1 ist erfasst, Satz 2 zeigt die Vorschläge 100 × 7 und das Wiederholungsfeld von Satz 1 hat den Fokus
- **WHEN** die Übungskarte angezeigt wird
- **THEN** stehen 100 und 7 normal in Platzhalterfarbe mit je „Vorschlag“ darunter, und Satz 2 hat keine gespeicherten Werte

#### Scenario: Löschen zeigt den Vorschlag wieder
- **GIVEN** der Nutzer hat ins leere Wiederholungsfeld mit Vorwert 8 die Zahl 9 getippt
- **WHEN** er die 9 wieder löscht
- **THEN** erscheinen 8 als Vorschlag und „Vorschlag“ darunter, und die gespeicherten Wiederholungen bleiben leer

#### Scenario: Erfasster Satz ohne Kennzeichnung
- **GIVEN** ein Satz ist mit 100 kg × 8 erfasst
- **WHEN** die Übungskarte angezeigt wird
- **THEN** steht unter seinen Feldern kein „Vorschlag“ und keine reservierte Leerzeile
