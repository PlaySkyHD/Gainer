## Why

Wer Gainer über einen KI-Assistenten nutzt, soll alles eingeben und ändern können, was die iOS-App erlaubt (Nutzerwunsch 2026-12-09, #818). Heute widersprechen sich die Regeln: `backend.instructions.md` verlangt schon Parität, `mobile.instructions.md` und `code-review.instructions.md` verlangen ein Schreib-Tool nur für **neue** Eingaben und nehmen Cardio und laufende Trainings pauschal aus. Bestehende Lücken fallen so nicht auf, und keine Prüfung meldet eine neue synchronisierte Datenart ohne Schreib-Tool.

## What Changes

- `.agents/instructions/backend.instructions.md`, Abschnitt „MCP-Connector“, erster Punkt: Parität als Standard (Lese-Tool für Angezeigtes, Schreib-Tool für Anlegen, Ändern, Löschen, auch für bestehende Eingaben) mit der vom Nutzer am 2026-12-10 bestätigten, nummerierten Ausnahmeliste (1 Sicherheit, 2 Live-Aufzeichnung, 3 Apple Health, 4 Geräte-Einstellungen ohne Sync, 5 Fremdkonto verknüpfen, 6 Reihenfolge in einer Mahlzeit). Weitere Ausnahmen nur mit Eintrag und Grund dort. MCP-eigene Funktionen ohne App-Gegenstück bleiben erlaubt.
- `.agents/instructions/mobile.instructions.md` und `.agents/instructions/code-review.instructions.md`: Verweis auf diese Regel statt eigener Cardio- und Live-Ausnahme.
- Neuer Test `tests/Gainer.IntegrationTests/ConnectorFlowTests.Parity.cs`: ordnet jeden Wert von `ResourceKind` Schreib-Tools, einer Ausnahme (Nummer und Grund) oder einer bekannten Lücke (Issue-URL) zu und prüft die Tools über `tools/list` einer Verbindung mit Schreibrecht. Heute: `DailyActivityDay` als Ausnahme 3, `CardioSession` als bekannte Lücke #833, alle übrigen mit ihren Tools, einschließlich `SavedFood` aus #828.

Non-Goals: keine neuen oder geänderten MCP-Tools (Sub-Issues #833–#837), keine Änderung an `GainerMcpGuidance`, MCP-Skills oder Datenschutzerklärung, kein Sync von Geräte-Einstellungen. Die Prüfung sieht nur Datenarten, keine Felder und keine Geräte-Einstellungen; diese Lücken bleiben Sache des Reviews.

Security: keine Auswirkung. Die Ausnahme „Sicherheit“ verweist nur auf `security.instructions.md`, die unverändert bleibt. Kein Breaking Change. Keine API, kein Datenmodell und keine Backend-Komponente ändert sich; der Test liest nur `tools/list`. Entwicklungsregel außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „MCP-Parität als Regel mit Prüfung“: Regel an einer Stelle mit Ausnahmeliste, Verweise von Mobile- und Review-Regeln, automatische Prüfung je synchronisierter Datenart.

## Impact

- Regeltexte: `.agents/instructions/backend.instructions.md`, `.agents/instructions/mobile.instructions.md`, `.agents/instructions/code-review.instructions.md`.
- Test: `tests/Gainer.IntegrationTests/ConnectorFlowTests.Parity.cs` (neu, Teil der Klasse `ConnectorFlowTests`).
- Spec: `openspec/specs/agent-workflows/spec.md`.
- Die Spec `ai-connector` ändern erst die Folge-Issues mit ihren Tools.
