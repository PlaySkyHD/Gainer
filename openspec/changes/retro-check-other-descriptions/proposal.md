# Proposal

## Why

Zwei Retro-Vorschläge widersprachen Regeln an anderer Stelle, und erst das Code-Review fand es (Issue #582). Der Vorschlag in #580 riet in `scripts/pr_wait.py` immer zum Dispatch und widersprach damit `create-pull-request`, Schritte 2–4. Der Vorschlag in #581 ließ `apps/mobile/README.md` aus, das dieselbe Golden-Regel anders beschrieb. Beide Male folgten ein Archiv-Revert, eine Nacharbeit und eine weitere Review-Runde. `retro` Schritt 4 verlangt nur den Abgleich mit dem Abschnitt, in den der Vorschlag kommt.

## What Changes

- `.agents/skills/retro/SKILL.md`, Schritt 4, nach dem Punkt „Read the section the Vorschlag goes into …“: Ändert ein Vorschlag ein Skript, einen Befehl, einen Workflow-Schritt oder eine Konvention, findet retro jede andere Stelle, die sie beschreibt (`git grep -n <script-command-or-term> origin/main -- . ':!openspec/changes/archive'`), und gleicht den Vorschlag mit ihr ab; widersprechende Stellen kommen in denselben Vorschlag; archivierte OpenSpec-Changes bleiben als Verlauf unverändert.

Non-Goals: dieselbe Regel in `refine-issue` aufnehmen, automatische Prüfung. Keine Security-Auswirkung, kein Breaking Change, keine API, kein Datenmodell, kein Backend; Agent-Regel außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass retro Vorschläge gegen alle Stellen prüft, die denselben Ablauf beschreiben.

## Impact

`.agents/skills/retro/SKILL.md` (Schritt 4).
