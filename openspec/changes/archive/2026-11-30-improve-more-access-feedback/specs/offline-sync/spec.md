## ADDED Requirements

### Requirement: Sync-Aktionen mit sichtbarem Ergebnis

Das Ergebnis von „Jetzt synchronisieren“ SHALL in der Fußnote stehen, mit Erfolgs- oder Warn-Haptik und VoiceOver-Ansage; offline MUST die Zeile deaktiviert sein und den Grund nennen. Im Screen „Sync & Gerät“ MUST eine neue Status- oder Fehlermeldung ins Bild gescrollt und angesagt werden, bei reduzierter Bewegung ohne Animation.

#### Scenario: Synchronisieren offline
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer den Abschnitt „Synchronisierung“ unter Mehr sieht
- **THEN** ist „Jetzt synchronisieren“ deaktiviert und die Fußnote sagt, dass es nur mit Verbindung geht

#### Scenario: Ergebnis wird angesagt
- **GIVEN** das Gerät ist online
- **WHEN** der Nutzer „Jetzt synchronisieren“ tippt und der Lauf abschließt
- **THEN** steht das Ergebnis in der Fußnote, VoiceOver sagt es an und das Gerät gibt Erfolgs-Haptik

### Requirement: Konfliktauswahl und Schreibgerät-Hinweis nach iOS-Muster

„Auswählen“ und „Auswahl beenden“ SHALL in der Toolbar stehen, ausgewählte Konflikte MUST für VoiceOver als „ausgewählt“ gelten. „Übergabe abbrechen“ SHALL rot sein. Der Hinweis „Dieses iPhone lädt nichts hoch“ MUST bei großer Schrift den Knopf unter den Text stellen und eine erfolgreiche Übernahme bestätigen.

#### Scenario: Konflikte auswählen
- **GIVEN** es gibt ungelöste Konflikte
- **WHEN** der Nutzer in der Toolbar „Auswählen“ und danach einen Konflikt antippt
- **THEN** trägt die Zeile einen Haken und VoiceOver liest sie als ausgewählt

#### Scenario: Hinweis bei großer Schrift
- **GIVEN** die Textgröße ist auf das Doppelte gestellt und ein anderes Gerät schreibt
- **WHEN** der Hinweis „Dieses iPhone lädt nichts hoch“ erscheint
- **THEN** steht „Übernehmen“ unter dem Text und nichts läuft über
