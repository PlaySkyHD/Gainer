# Proposal

## Why

In PR #1238 enthielt eine Gitar-Freigabe Inline-Code mit einem Tag (`` `<body` ``). `parse_sections` in `scripts/pr_wait.py` gibt Markdown unverändert an `HTMLParser`; der liest das Tag, verliert den folgenden Text samt Schlussformel, und das Skript meldet `action needed`, während die CI noch läuft (Issue #1243).

## What Changes

- `escape_code_spans` ersetzt vor dem Parsen in einzeiligen Markdown-Code-Spans `<` durch `&lt;`. Die Abschnittstexte zeigen weiter den Originaltext.
- Zeilen, die mit einem Tag oder HTML-Kommentar beginnen, und Backticks ohne gleich langes Gegenstück bleiben unverändert.

Non-Goals: Schlussformeln (#1240), Hinweise ohne Review (#1247), Codeblöcke und mehrzeilige Code-Spans, `snippet`. Keine Security-Auswirkungen: Nur Top-Level-Kommentare von `gitar-bot[bot]` können Info werden, ihr Text bleibt Daten. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Inline-Code in Gitar-Kommentaren ist Text“.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
