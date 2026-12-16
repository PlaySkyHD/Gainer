## ADDED Requirements

### Requirement: Intensitätshinweis an der Grenze

Der Intensitätshinweis eines Cardio-Blocks SHALL wie der Server nach Trim in UTF-16-Einheiten gezählt werden, Grenze 200. Ab 80 % der Grenze SHALL ein Zähler unter dem Feld stehen, darüber rot mit „bitte kürzen“. Über der Grenze MUST „Fertig“ gesperrt sein; Abbrechen und Wegwischen MUST wie bisher funktionieren. Die App MUST den Text nicht kürzen.

#### Scenario: Hinweis mit Emoji über der Grenze
- **GIVEN** das Sheet eines Cardio-Blocks im Planeditor
- **WHEN** der Nutzer 199 Buchstaben und ein Emoji eingibt (201 Einheiten nach Trim)
- **THEN** bleibt der Text vollständig im Feld, der Hinweis zeigt „201 / 200, bitte kürzen“, und „Fertig“ ist gesperrt

#### Scenario: Hinweis genau an der Grenze
- **WHEN** der Nutzer 198 Buchstaben und ein Emoji eingibt (200 Einheiten)
- **THEN** lässt „Fertig“ den Block übernehmen

#### Scenario: Kurzer Hinweis
- **WHEN** der Hinweis unter 160 Einheiten bleibt
- **THEN** zeigt das Sheet keinen Zähler
