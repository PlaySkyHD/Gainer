## Why

Das Refinement verlangt für jede Rechenregel eine fachliche Quelle, nennt aber keinen Weg zum Volltext (#1195). Die PMC-Webseite kann statt des Artikels eine reCAPTCHA-Seite mit HTTP 200 liefern, und die Websuche nennt die Schwellen oft nicht.

## What Changes

- `.agents/skills/refinement-readiness.md` nennt im Punkt „Rechenregeln …“ den Abruf: NCBI E-utilities (`efetch`) zuerst, Europe PMC als Ersatz.
- Als Volltext gilt nur eine Datei nach Exit 0 mit `<body`. Sonst wählt das Refinement eine andere Quelle.
- Schwellen stammen aus dem Text des Artikels, nicht aus dem Suchtreffer.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Volltext von Studien im Refinement“.

## Non-Goals

Skript für den Abruf, Quellen ohne PMC-Nummer, Änderungen an bestehenden Rechenregeln, MCP-Skills, App oder Backend.
