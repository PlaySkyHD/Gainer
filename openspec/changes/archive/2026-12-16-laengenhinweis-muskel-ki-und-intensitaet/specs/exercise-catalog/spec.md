## ADDED Requirements

### Requirement: Eigene Antwort an der Servergrenze

Die eigene Antwort im KI-Dialog SHALL wie der Server nach Trim in UTF-16-Einheiten gezählt werden, Grenze 300. Ab 80 % der Grenze SHALL ein Zähler unter dem Feld stehen, darüber rot mit „bitte kürzen“. Über der Grenze MUST Senden per Taste und Eingabetaste gesperrt sein. Die App MUST den Text nicht kürzen.

#### Scenario: Antwort mit Emoji über der Grenze
- **GIVEN** eine Rückfrage der KI
- **WHEN** der Nutzer 299 Buchstaben und ein Emoji eingibt (301 Einheiten)
- **THEN** bleibt der Text vollständig im Feld, der Hinweis zeigt „301 / 300, bitte kürzen“, „Antworten“ ist gesperrt, und es geht keine Anfrage an den Server

#### Scenario: Antwort genau an der Grenze
- **WHEN** der Nutzer 298 Buchstaben und ein Emoji eingibt (300 Einheiten)
- **THEN** lässt sich die Antwort senden

#### Scenario: Kurze Antwort
- **WHEN** die Antwort unter 240 Einheiten bleibt
- **THEN** zeigt das Sheet keinen Zähler
