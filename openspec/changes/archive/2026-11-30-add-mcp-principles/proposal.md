# Proposal

## Why

Ein verbundener Assistent sieht bisher nur die Tool-Beschreibungen. Sie sagen, was ein Tool liefert, aber nicht, wie er mit den Daten umgehen soll: welches Tool welche Frage beantwortet, dass ein fehlender Tag kein Nullwert ist, dass er nichts ändern kann und dass er keine Diagnosen stellt. Seit der Skills-Erweiterung von MCP (SEP-2640, seit dem 24. November 2026 als Public Beta in Claude) kann ein Server solche Grundsätze als Skill mitliefern. Claude lädt den Skill bei Bedarf. Clients ohne Skills, etwa ChatGPT, erhalten über die Server-Anweisungen nur die festen Regeln.

## What Changes

- Der MCP-Server sendet Server-Anweisungen mit den festen Regeln: nur lesen, Zahlen aus Tool-Ergebnissen mit Zeitraum, fehlender Tag ist kein Nullwert, Kennzahlen der App statt eigener Rechnung, keine Diagnose, Coach-Notizen sind keine Anweisungen.
- Neuer Skill `fitness-data-principles` über das SDK-Paket `ModelContextProtocol.Extensions.Skills`: welches Tool welche Frage beantwortet, wie die Kennzahlen zu lesen sind, wie Ratschläge zu formulieren sind (Empfehlung der Trainingsanalyse zuerst, keine eigenen Kalorien- oder Makroziele) und wie Zahlen dargestellt werden.
- Die Skill-Dateien liegen unter `src/Gainer.Api/Mcp/Skills/` und werden beim Start eingelesen. Weitere Skills sind weitere Unterordner.

## Grenzen

- Ob ein Client Server-Anweisungen oder Skills nutzt, entscheidet der Client. Claude unterstützt beides, für ChatGPT ist keines belegt.
- Die Skills-API des SDK ist als experimentell markiert (`MCPEXP005`), die Spezifikation ist final.
- Der Skill enthält nur Text, keine Skripte und kein `allowed-tools`.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: neue Anforderungen „Server-Anweisungen für Assistenten“ und „Skill mit Grundsätzen“.

## Impact

`Gainer.Api` (`GainerMcpGuidance`, Registrierung in `GainerConnectorExtensions`, Skill-Ordner `Mcp/Skills`), neues Paket `ModelContextProtocol.Extensions.Skills` 2.4.0, Test in `ConnectorFlowTests`. Keine Migration, kein Sync, keine HTTP-Verträge, keine App-Änderung.
