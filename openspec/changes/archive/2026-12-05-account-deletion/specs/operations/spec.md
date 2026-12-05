## ADDED Requirements

### Requirement: Löschanfragen im Runbook

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Löschanfragen“ enthalten: Anfrage prüfen (Absender gleich Konto-Mail), Konto deaktivieren, endgültig löschen und mit Textvorlage zu Frist, Backups (bis zu 12 Monate) und Geräten antworten. Die beantworteten Anfragen mit Datum MUST als Löschliste dienen, die nach jeder Wiederherstellung ab dem Snapshot-Zeitpunkt erneut ausgeführt wird. Er MUST die 90-Tage-Grenze der Geräte nennen.

#### Scenario: Löschung nach Wiederherstellung
- **GIVEN** der Betreiber stellt die Datenbank aus einem Snapshot wieder her
- **WHEN** er dem Runbook folgt
- **THEN** löscht er jedes Konto aus den beantworteten Anfragen seit dem Snapshot-Zeitpunkt erneut

#### Scenario: Grenzen genannt
- **WHEN** jemand den Abschnitt „Löschanfragen“ liest
- **THEN** steht dort, dass Geräte, die länger als 90 Tage offline waren oder auf denen inzwischen ein anderes Konto angemeldet ist, ihre lokale Kopie erst beim Entfernen der App verlieren, und dass `BACKUP_KEEP_MONTHLY` über 12 eine Anpassung der Datenschutzseite verlangt

## MODIFIED Requirements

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
- **THEN** antwortet `https://<GAINER_SITE>/datenschutz` mit HTTP-Status 200, und `grep -c 'nicht konfiguriert'` auf die Seite ergibt 0, auch für `GAINER_PRIVACY_TRANSFERS`
- **AND** Name samt Postanschrift und Kontakt-Mail des Verantwortlichen sind vollständig
- **AND** der Betreiber hat je Anbieter Vertragsgesellschaft, Region der Verarbeitung (z. B. die tatsächliche B2-Region) und Grundlage der Übermittlung geprüft sowie, ob und wie lange der Host-Webserver IP-Adressen protokolliert, und diese Angaben stehen in `GAINER_PRIVACY_TRANSFERS`

#### Scenario: Review Notes stimmen mit der App überein
- **GIVEN** die englischen Review Notes
- **WHEN** ein Prüfer die App nutzt
- **THEN** findet er die Einladungspflicht, das Demo-Konto, die deutsche Oberfläche, den einmaligen Zustimmungsdialog vor KI-Funktionen, den Widerruf unter Mehr → Datenschutz und den optionalen Apple-Health-Zugriff so vor, wie die Notes sie beschreiben

#### Scenario: Löschanfrage ohne Löschfunktion
- **GIVEN** ein Tester bittet per Mail um Löschung seines Kontos
- **WHEN** der Betreiber dem Runbook folgt
- **THEN** folgt er dem Abschnitt „Löschanfragen“ und nicht einem manuellen SQL-Verfahren
