# Proposal: Kein Clienttext aus dem MCP-Server im Log

## Why

Das MCP-SDK schreibt Werkzeugnamen, Ressourcen-Adressen und Methodennamen, die ein KI-Client sendet, im Wortlaut ins Betriebsprotokoll (#1317). Prompt-Inhalte gehören nicht in Logs.

## What Changes

- Die Logkategorie des MCP-Servers im SDK ist abgeschaltet.
- Unerwartete Fehler registrierter Werkzeuge loggt Gainer selbst, mit registriertem Namen und Exception. Ablehnungen an den Assistenten (`McpException`) loggt Gainer nicht; der Nutzungszähler zeigt ihre Anzahl.

## Capabilities

### Modified Capabilities

- `ai-connector`: neue Anforderung „Kein Clienttext aus dem MCP-Server im Log“.

## Impact

- `GainerApiExtensions`, `GainerConnectorExtensions`. Antworten an den Client, Zähler, Datenschutzseite und MCP-Skills bleiben unverändert.
