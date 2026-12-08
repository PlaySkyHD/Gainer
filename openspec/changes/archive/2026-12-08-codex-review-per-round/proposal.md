# Proposal

## Why

`.agents/skills/code-review/SKILL.md` sieht nur einen unabhängigen Claude-Reviewer vor, und Schritt 2 verbietet „eine parallele zweite Review derselben Runde“. `pr-delivery/references/merge-gate.md` verlangt nur das Claude-Review. Bei #774 (PR #776) fand ein zusätzliches Codex-Review auf Nutzerwunsch in drei Runden fünf wichtige Fehler, die Claude am selben Head nicht meldete; in Runde 3 meldete Claude keinen Befund, Codex einen. Der Nutzer will das Codex-Review dauerhaft in jeder Runde und nimmt den Mehrverbrauch bewusst an (#777).

## What Changes

- `.agents/skills/code-review/SKILL.md`: description und Einleitung nennen das zusätzliche Codex-Review je Runde in T3. Schritt 2 verbietet nur noch eine zweite *Claude*-Review derselben Runde. Neuer Abschnitt „Zusätzliches Codex-Review“ vor „Optionale PR-Bots“ mit Start je Runde parallel zum Claude-Task, Modellwahl aus dem Live-Katalog (Nutzervorgabe vor leistungsfähigstem GPT-Modell, `reasoningEffort: medium`, keine feste Modell-ID), Request-ID `review-<issue>-codex-round<n>`, Triage nach Abschluss beider Tasks, nicht blockierender belegter Nichtverfügbarkeit und Regelabdeckung. Die Lieferliste nennt Codex-Provider, Modell, Stufe, Task-ID und Head-SHA oder den Beleg der Nichtverfügbarkeit.
- `.agents/skills/pr-delivery/references/merge-gate.md`: Das Codex-Review am aktuellen Head ist abgeschlossen und seine Befunde sind erledigt, oder seine Nichtverfügbarkeit ist belegt.

Non-Goals: `review_brief.py` bleibt unverändert (modellneutral); `pr-delivery/SKILL.md`, `implement-issue/SKILL.md` und `architecture.md` bleiben unverändert, weil sie ein Zusatz-Review nicht ausschließen; kein natives Codex-Fallback außerhalb von T3; keine Usage-Grenze; keine weiteren Provider. Die Anforderung „Unabhängiges Claude-Code-Review“ bleibt unverändert.

Security-Auswirkungen: Der Codex-Task ist read-only und erhält denselben Brief ohne Secrets. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Zusätzliches Codex-Review je Runde“.

## Impact

Betroffen sind `.agents/skills/code-review/SKILL.md` und `.agents/skills/pr-delivery/references/merge-gate.md`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert. Jede Review-Runde verbraucht zusätzlich einen Codex-Task.
