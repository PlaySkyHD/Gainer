# Proposal

## Why

Vier Retros vom 16.12.2026 (#1110, #1120, #1118, #1114) zeigen Lücken in den Agent-Regeln: Produktfragen im Refinement setzen Code-Wissen voraus, die Vollständigkeitsprüfung neuer Aufzählungswerte übersieht Werte, deren Verhalten übernommen wird, VoiceOver liest Text und Taste in einem `ListView`-Kind zusammen, und der lokale Format-Check weicht von der CI ab (`--severity info` fehlt). Jede Lücke kostete eine zusätzliche Runde.

## What Changes

- `refinement-readiness.md`: Die erste Produktfrage erklärt das Feature zuerst in Nutzersprache und nennt je Option die Folge für den Nutzer.
- `refinement-readiness.md`, Designphase: neuer Punkt zu neuen Aufzählungswerten (auch die Werte suchen, deren Verhalten übernommen wird) und Verweis auf die Titelregel für Spec-Anforderungen bei fortlaufenden Zählern.
- `mobile.instructions.md`, „Oberfläche“: VoiceOver-Falle in `ListView` mit `Semantics(container: true)` und Testhinweis.
- `scripts/verify.ps1`: `dotnet format` mit `--severity info` wie `ci.yml`.
- `backend.instructions.md`, „Code“: lokaler Befehl, der dem CI-Format-Check entspricht.

Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: MODIFIED „Bestand vor der ersten Produktfrage im Refinement“; ADDED für Aufzählungswerte und Spec-Titel, VoiceOver in Listen und lokalen Format-Check.

## Impact

Nur Agent-Regeln (`.agents/skills/refinement-readiness.md`, `.agents/instructions/mobile.instructions.md`, `.agents/instructions/backend.instructions.md`), das Prüfskript `scripts/verify.ps1` und die Spec `agent-workflows`. Keine APIs, Datenmodelle, Backend-Komponenten oder App-Funktionen; keine Security-Auswirkung, keine Nutzer- oder Fitnessdaten. Gehört zur Entwicklungsumgebung, nicht zur Kernjourney.

Non-Goals: Produktcode, Datenschutz, MCP-Skills und `.githooks/check-format.sh` (prüft bewusst nur Whitespace) bleiben unverändert.
