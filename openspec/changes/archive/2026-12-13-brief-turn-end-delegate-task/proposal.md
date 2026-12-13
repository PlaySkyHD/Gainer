# Proposal

## Why

Der Pflichtsatz im Brief aus `deliver-issues/SKILL.md` erlaubt ein Turn-Ende nur beim Warten auf den PR-Watch und nach dem Abschlussbericht; zusätzlich sollen delegierte Läufe alle Subagents im Vordergrund abwarten. `code-review` verlangt in T3 aber je Review-Runde einen `delegate_task` (Claude-Review und paralleles Codex-Review). Ein solcher Task lässt sich nicht im Vordergrund abwarten (`mode: "wait"` höchstens 45 s), sein Abschluss weckt den Thread. Sessions desselben Batches verstießen deshalb entweder gegen den Brief (#849) oder gegen code-review Schritt 2 (#848, #833).

## What Changes

- `deliver-issues/SKILL.md`: Der Pflichtsatz im Brief erlaubt zusätzlich das Turn-Ende beim Warten auf einen laufenden T3-`delegate_task`.
- `deliver-issues/SKILL.md`, Steuerung delegierter Agents: Die Vordergrundregel gilt nur für Subagents über das Agent-Tool. Auf einen T3-`delegate_task` warten Läufe mit Turn-Ende; nach Wake oder Anstoß prüfen sie den Task per `task_status` und starten keinen zweiten Task derselben Runde.
- Hauptspec `agent-workflows`: Anforderung „Brief verbietet Turn-Ende nach Teilskill“ nennt die Ausnahme und erhält ein Szenario für das Warten auf eine Review-Runde.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Brief verbietet Turn-Ende nach Teilskill“.

## Impact

- Betroffen: `.agents/skills/deliver-issues/SKILL.md`, `openspec/specs/agent-workflows/spec.md`. Keine Produktfunktion, kein Code, keine Skripte oder Tests, die die Sätze pinnen.
- Non-Goals: Wahl zwischen nativem Subagent und `delegate_task` in `code-review` (#953); Heartbeat in `batch-delivery.md` bleibt unverändert, weil ein Anstoß während eines laufenden Tasks nur eine `task_status`-Prüfung auslöst.
