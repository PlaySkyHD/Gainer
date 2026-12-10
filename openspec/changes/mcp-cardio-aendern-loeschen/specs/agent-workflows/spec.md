## MODIFIED Requirements

### Requirement: MCP-Parität als Regel mit Prüfung
`backend.instructions.md` (Abschnitt „MCP-Connector“) SHALL Parität von der App zum MCP-Server festlegen: Angezeigtes liefert ein Lese-Tool, Anlegen, Ändern und Löschen ein Schreib-Tool, auch für bestehende Eingaben. Ausnahmen SHALL nur dort nummeriert mit Grund stehen; Mobile- und Review-Regeln SHALL darauf verweisen. `ConnectorFlowTests.Parity` SHALL jedem `ResourceKind` Schreib-Tools, eine Ausnahme oder eine bekannte Lücke mit Issue-URL zuordnen.

#### Scenario: Neue Datenart ohne Schreib-Tool
- **GIVEN** ein PR fügt `ResourceKind` einen Wert hinzu und trägt ihn weder mit Schreib-Tools noch als Ausnahme oder bekannte Lücke in die Zuordnungstabelle ein
- **WHEN** `ConnectorFlowTests.Parity` läuft
- **THEN** scheitert der Test mit einer Meldung, die die Datenart nennt

#### Scenario: Datenart mit eingetragener Ausnahme
- **GIVEN** `DailyActivityDay` steht als Ausnahme 3 (Import aus Apple Health) mit Grund in der Tabelle
- **WHEN** `ConnectorFlowTests.Parity` läuft
- **THEN** besteht der Test für diese Datenart, ohne ein Schreib-Tool zu verlangen

#### Scenario: Tool-Name ohne Schreib-Tool
- **GIVEN** die Tabelle nennt für eine Datenart ein Tool, das `tools/list` einer Verbindung mit Schreibrecht nicht liefert oder das `readOnlyHint=true` trägt
- **WHEN** `ConnectorFlowTests.Parity` läuft
- **THEN** scheitert der Test mit einer Meldung, die Datenart und Tool-Namen nennt

#### Scenario: Bekannte Lücke mit Folge-Issue
- **GIVEN** eine Datenart steht als bekannte Lücke mit der URL ihres Folge-Issues in der Tabelle
- **WHEN** `ConnectorFlowTests.Parity` läuft
- **THEN** besteht der Test für diese Datenart, ohne ein Schreib-Tool zu verlangen
- **AND** eine Lücke ohne gültige Issue-URL lässt den Test mit einer Meldung scheitern, die die Datenart nennt

#### Scenario: Geschlossene Lücke
- **GIVEN** `CardioSession` stand als bekannte Lücke mit der URL von #833 in der Tabelle
- **WHEN** #833 `update_cardio_session` und `delete_cardio_session` liefert
- **THEN** führt die Tabelle `CardioSession` mit diesen beiden Schreib-Tools statt als bekannte Lücke, und der Test verlangt, dass beide mit Schreibrecht in `tools/list` stehen

#### Scenario: Eingabe der App ohne Schreib-Tool im Review
- **GIVEN** ein Diff fügt der App eine Eingabe hinzu, die kein Schreib-Tool erhält und unter keine Ausnahme in `backend.instructions.md` fällt
- **WHEN** das Code-Review den Diff prüft
- **THEN** meldet es die fehlende Parität als Befund, auch wenn die Eingabe ein Feld einer bestehenden Datenart ist, das der Test nicht sieht

#### Scenario: MCP-eigene Funktion ohne Gegenstück in der App
- **GIVEN** ein Schreib-Tool ermöglicht etwas, das die App nicht erfassen kann, etwa eine Cardio-Einheit nachtragen
- **WHEN** ein Review die Parität prüft
- **THEN** ist das Tool erlaubt, und die App zeigt die geschriebenen Daten wie andere mit sichtbarer Herkunft
