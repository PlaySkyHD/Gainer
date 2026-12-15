# Proposal

## Why

Im Refinement zu #969 (PR #1043) stand dieselbe Regel in drei Zieldateien mit unterschiedlichen Bedingungen: `merge-gate.md` integrierte main bei einem gemeldeten Konflikt oder roter Baum-Validierung, `batch-delivery.md` und die MODIFIED-Anforderung nur beim Konflikt. Die Umsetzung übernahm den Wortlaut, das Claude-Review bestätigte ihn, erst Gitar fand den Widerspruch (`discussion_r4917339511`). Das kostete einen Revert des Archivs, eine weitere Review-Runde sowie einen CI- und Sonar-Zyklus. `refinement-readiness.md` prüft Widersprüche nur zwischen Issues (Paketprüfung Punkt 1), nicht zwischen den Zieldateien eines Designs.

## What Changes

- `.agents/skills/refinement-readiness.md`, Designphase: neuer Punkt direkt nach „Geordnete Umsetzungsschritte …“. Die vollständige Bedingung einer Regel steht in einer Datei, die übrigen verweisen darauf; nennt eine weitere Datei (etwa eine Spec-Anforderung) die Regel selbst, übernimmt sie alle Bedingungen und Ausnahmen. Vor `ready` werden die Fassungen nebeneinandergelegt.
- Neue ADDED-Anforderung in `agent-workflows`.

Non-Goals: keine Änderung an Paketprüfung Punkt 1 (Widersprüche zwischen Issues) und an `retro/SKILL.md` (gleiche Idee für Retro-Vorschläge); keine Prüfung im Code-Review statt im Refinement. Keine Security-Auswirkungen, keine Breaking Changes.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gleiche Regel in mehreren Zieldateien eines Designs“.

## Impact

Nur Agent-Regeln (Markdown) und die Hauptspec `agent-workflows`. Keine APIs, Datenmodelle oder Backend-Komponenten; betrifft keine Produkt-Journey.
