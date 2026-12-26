## MODIFIED Requirements

### Requirement: Spec-Länge in der Designphase
Legt ein Design den Wortlaut einer Spec-Anforderung fest, SHALL es die Zeichen ohne Szenarien zählen, unabhängig von der Locale und wie `openspec validate`: ADDED höchstens 500; ein MODIFIED-Text über 500 SHALL nicht länger werden als bisher, sonst kommt die neue Pflicht als eigene ADDED-Anforderung ins Design.

#### Scenario: Erweiterung einer langen Anforderung
- **GIVEN** eine bestehende Anforderung hat 480 Zeichen und das Issue ergänzt eine Pflicht von 60 Zeichen
- **WHEN** die Designphase den Wortlaut festlegt
- **THEN** steht die neue Pflicht als eigene ADDED-Anforderung im Design und die bestehende bleibt unverändert.

#### Scenario: Umlaute und Emoji ohne UTF-8-Locale
- **GIVEN** ein Anforderungstext mit Umlauten und Emoji und eine Shell mit `LC_ALL=C`
- **WHEN** die Designphase ihn mit dem Befehl aus `refinement-readiness.md` zählt
- **THEN** ist das Ergebnis dieselbe Länge, an der `openspec validate --strict` die Grenze prüft: ein Umlaut zählt 1, ein Emoji wie 🟡 zählt 2
