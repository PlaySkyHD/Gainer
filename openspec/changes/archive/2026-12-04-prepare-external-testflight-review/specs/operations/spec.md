## ADDED Requirements

### Requirement: Externes TestFlight vorbereitet

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Externes TestFlight / Beta App Review“ mit Prüfkonto, Demodaten, Test Information, Prüfungen vor der Einreichung, Gruppenverwaltung, Löschanfragen und kopierfertigen Texten auf Deutsch und Englisch enthalten. Die Review Notes MUST jeweils kürzer als 4000 Byte sein. Der Abschnitt MUST NOT Zugangsdaten, konkrete Mail-Adressen oder Namen enthalten.

#### Scenario: Prüfkonto ohne echte Daten
- **GIVEN** der Betreiber legt das Prüfkonto nach dem Runbook an
- **WHEN** er es für die Beta App Review vorbereitet
- **THEN** entsteht es per Einladung ohne Adminrechte, enthält nur ausgedachte Trainings, Mahlzeiten und Check-ins, hat weder Strava, MCP noch Apple Health verbunden und hat die KI-Zustimmung noch nicht erteilt

#### Scenario: Keine Zugangsdaten im Repository
- **GIVEN** der Abschnitt im Runbook
- **WHEN** jemand ihn liest
- **THEN** stehen Passwort, Mail-Adressen und Namen nur im Passwortmanager bzw. in App Store Connect, und die Datenschutz-URL steht als `https://<GAINER_SITE>/datenschutz` mit dem Hinweis, die tatsächliche Domain einzusetzen

#### Scenario: Platzhalter vor der Einreichung geprüft
- **GIVEN** die erste Einreichung zur Beta App Review steht an
- **WHEN** der Betreiber die Prüfungen des Abschnitts ausführt
- **THEN** ergibt `curl -s https://<GAINER_SITE>/datenschutz | grep -c 'nicht konfiguriert'` den Wert 0, und der Host-Webserver schreibt keine Zugriffslogs mit IP-Adressen, oder die Datenschutzseite nennt sie

#### Scenario: Review Notes stimmen mit der App überein
- **GIVEN** die englischen Review Notes
- **WHEN** ein Prüfer die App nutzt
- **THEN** findet er die Einladungspflicht, das Demo-Konto, die deutsche Oberfläche, den einmaligen Zustimmungsdialog vor KI-Funktionen, den Widerruf unter Mehr → Datenschutz und den optionalen Apple-Health-Zugriff so vor, wie die Notes sie beschreiben

#### Scenario: Löschanfrage ohne Löschfunktion
- **GIVEN** ein Tester bittet per Mail um Löschung seines Kontos
- **WHEN** der Betreiber dem Runbook folgt
- **THEN** deaktiviert er das Konto in der Kontoverwaltung, nennt, dass dies keine Löschung ist, und verweist auf die Backlog-Idee #637 statt auf ein manuelles SQL-Verfahren
