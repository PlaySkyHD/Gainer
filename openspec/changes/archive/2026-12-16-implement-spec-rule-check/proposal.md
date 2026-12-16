# Proposal

## Why

In PR #1121 (Issue #1110) nannten zwei Spec-Anforderungen eine Regel aus `.agents/` ohne alle Bedingungen; die Korrektur kostete eine zweite Review-Runde und einen Revert-Zyklus. Der Abgleich „Fassungen nebeneinanderlegen“ aus `refinement-readiness.md` gilt nur für die Designphase, `implement-issue` Schritt 2 übernimmt ihn nicht (Retro-Issue #1123).

## What Changes

- `implement-issue` Schritt 2: Nennt eine Delta-Anforderung eine Regel, die auch in einer Datei unter `.agents/` steht, legt der Agent vor dem Archivieren beide Fassungen nebeneinander und übernimmt fehlende Bedingungen oder Ausnahmen in den Delta; Verweis auf den Punkt „Legt das Design dieselbe Regel …“ in `refinement-readiness.md`.

Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Spec-Anforderung vor dem Archivieren mit der Regel abgleichen“. Die bestehende Anforderung „Gleiche Regel in mehreren Zieldateien eines Designs“ bleibt unverändert: Sie regelt die Designphase, und ihr Text (382 Zeichen) läge mit der neuen Pflicht über 500.

## Impact

Nur die Agent-Regel `.agents/skills/implement-issue/SKILL.md` und die Spec `agent-workflows`. Keine APIs, Datenmodelle, Backend-Komponenten oder App-Funktionen; keine Security-Auswirkung, keine Nutzer- oder Fitnessdaten. Gehört zur Entwicklungsumgebung, nicht zur Kernjourney.

Non-Goals: `refinement-readiness.md` bleibt Quelle der Designphase-Regel und unverändert; kein neuer Skill-Aufruf, kein Eintrag in `layers.json` (Referenz, kein Skill).
