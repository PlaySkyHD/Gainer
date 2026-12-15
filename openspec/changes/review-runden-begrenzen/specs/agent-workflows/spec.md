## ADDED Requirements

### Requirement: Hinweise ohne Fehler ohne neuen Head
`implement-issue` und `pr-delivery` SHALL im PR nur bestätigte Fehler und Merge-Blocker beheben: Befunde Kritisch oder Wichtig, die die Triage bestätigt, sowie rote CI, rotes Sonar-Gate oder Konflikte. Ein Befund ohne bestätigten Fehler (Hinweis, Formulierung, Stil, Härtung ohne verletzte Zusage) SHALL begründet belassen oder als Folge-Issue erfasst werden, ohne neuen Head und ohne neue Runde. Der Bericht SHALL ihn mit Grund ausweisen.

#### Scenario: Runde meldet nur Hinweise
- **GIVEN** eine Review-Runde meldet nur Hinweise ohne bestätigten Fehler
- **WHEN** der Workflow die Befunde triagiert
- **THEN** bleibt der Head unverändert, es folgt keine weitere Runde, und die Hinweise stehen mit Grund oder Folge-Issue in der Prior-Datei und im Bericht

#### Scenario: Bestätigter Fehler neben Hinweisen
- **GIVEN** eine Runde meldet einen bestätigten Fehler der Stufe Wichtig und zwei Hinweise
- **WHEN** der Workflow den Fehler behebt
- **THEN** enthält der neue Head nur diesen Fix, und die Hinweise bleiben begründet belassen oder werden als Folge-Issue erfasst

### Requirement: Höchstens drei Review-Runden je Issue
Je Issue SHALL es höchstens drei `code-review`-Runden an verschiedenen Heads geben. Runden vor dem Push, Folgerunden und Merge-Nachprüfungen zählen mit, eine Nachprüfung fehlender Regelabdeckung am selben Head nicht. Wäre eine vierte Runde nötig, SHALL der Workflow nicht mergen, sondern anhalten und den Nutzer mit Befund und Stand fragen, in agentic als Blocker mit konkreter Frage, in hybrid direkt. Eine vierte Runde SHALL erst nach seiner Antwort starten.

#### Scenario: Dritte Runde meldet einen bestätigten Fehler
- **GIVEN** ein agentic-Lauf hatte drei Review-Runden, und die dritte meldet einen bestätigten Fehler
- **WHEN** der Workflow über das weitere Vorgehen entscheidet
- **THEN** meldet er einen Blocker mit Befund, Head, Rundenzahl und konkreter Frage, mergt nicht und startet keine vierte Runde

#### Scenario: Main-Merge nach drei Runden
- **GIVEN** ein hybrid-Lauf hatte drei Review-Runden, und ein Konflikt erzwingt einen Main-Merge
- **WHEN** der neue Head eine Merge-Nachprüfung bräuchte
- **THEN** hält der Workflow vor der Merge-Nachprüfung an und fragt den Nutzer direkt

### Requirement: Härtung externer Infrastruktur nur bei verletzter Zusage
`code-review.instructions.md` SHALL festlegen, dass Hinweise zu Betriebsdokumentation oder Härtung von Infrastruktur außerhalb des Repositorys, etwa Beispielkonfigurationen in Runbooks, nur dann ein Befund sind, wenn sie eine Zusage aus Spec, Datenschutzseite oder Akzeptanzkriterien verletzen.

#### Scenario: Härtungsvorschlag ohne Zusage
- **GIVEN** ein Reviewer schlägt eine zusätzliche Option für eine Beispielkonfiguration im Runbook vor, die keine Zusage betrifft
- **WHEN** er seinen Bericht schreibt
- **THEN** meldet er den Vorschlag nicht als Befund

#### Scenario: Verletzte Zusage der Spec
- **GIVEN** eine Runbook-Beispielkonfiguration widerspricht einer Anforderung der Spec
- **WHEN** der Reviewer den Diff prüft
- **THEN** meldet er einen Befund und nennt die verletzte Anforderung
