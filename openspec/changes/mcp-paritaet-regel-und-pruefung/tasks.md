## 1. Regeltexte

- [x] 1.1 `backend.instructions.md`, Abschnitt „MCP-Connector“, erster Punkt durch die Parität mit Ausnahmeliste 1–6, dem Satz zu weiteren Ausnahmen, dem Sync-Satz, dem Verweis auf `ConnectorFlowTests.Parity` und dem Absatz zu MCP-eigenen Funktionen ersetzen (Wortlaut aus #818, „Soll“). Prüfung: Diff gegen den Wortlaut im Issue.
- [x] 1.2 `mobile.instructions.md`, Abschnitt „MCP-Connector“: letzten Satz durch den Verweis „Jede Eingabe der App braucht ein Schreib-Tool; Parität und die einzigen Ausnahmen stehen in `backend.instructions.md`, Abschnitt „MCP-Connector“.“ ersetzen. `code-review.instructions.md`: „eine neue Eingabe der App ohne Schreib-Tool (außer Cardio und laufenden Trainings)“ durch „eine Eingabe der App ohne Schreib-Tool, die nicht unter die Ausnahmen in `backend.instructions.md` („MCP-Connector“) fällt“ ersetzen. Prüfung: `git grep -n -i -E "ausgenommen sind Cardio|außer Cardio|Cardio und laufende|neue Eingabe der App" -- . ':!openspec/changes/archive'` ohne Treffer.

## 2. Paritätstest

- [x] 2.1 `tests/Gainer.IntegrationTests/ConnectorFlowTests.Parity.cs` anlegen: Tabelle `Dictionary<ResourceKind, Parity>` mit jedem Wert von `ResourceKind`, `DailyActivityDay` als Ausnahme 3, `CardioSession` als bekannte Lücke https://github.com/PlaySkyHD/Gainer/issues/833, `SavedFood` mit `save_saved_food` und `archive_saved_food`; Test liest `tools/list` einer Verbindung mit Schreibrecht und scheitert bei fehlender Datenart, unbekanntem oder lesendem Tool mit Datenart und Tool-Namen in der Meldung. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter "FullyQualifiedName~ConnectorFlowTests"` grün.
- [x] 2.2 Gegenprobe Akzeptanzkriterium 2: lokal den Eintrag `UserProfile` entfernen und einen Tool-Namen verfälschen; der Lauf scheitert mit je einer Meldung, die die Datenart und den Tool-Namen nennt. Dauerhaft prüft `ParityCheckNamesEveryMissingTypeAndEveryToolThatIsNoWriteTool` dieselben Meldungen ohne Datenbank. Danach Tabelle wiederherstellen. Prüfung: rote Läufe im PR-Text genannt.

## 3. Validierung

- [x] 3.1 `openspec validate mcp-paritaet-regel-und-pruefung --strict` grün; `dotnet build` des Testprojekts ohne Analyzer-Warnungen. Prüfung: Befehlsausgabe.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
- Nach dem Merge ersetzen #833 (Tools für `CardioSession`) und #837 (neue Datenart Intervall-Vorlagen) ihre Zeilen in der Tabelle.
