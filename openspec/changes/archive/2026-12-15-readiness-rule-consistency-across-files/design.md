# Design

## Context

Die Designphase in `.agents/skills/refinement-readiness.md` (Abschnitt „Designphase im Refinement“) listet, was ein Design festhält. Widersprüche prüft bisher nur die Paketprüfung Punkt 1, und zwar zwischen Issues. `retro/SKILL.md` kennt „Put a rule in one file and point to it from others“, aber nur für Retro-Vorschläge.

## Goals / Non-Goals

**Goals:** Eine Regel, die ein Design in mehreren Zieldateien festlegt, hat überall dieselben Bedingungen, bevor das Issue `ready` wird.

**Non-Goals:** Paketprüfung Punkt 1 und `retro/SKILL.md` bleiben unverändert; kein zusätzlicher Prüfschritt im Code-Review.

## Decisions

- Neuer Punkt in der Designphase direkt nach „Geordnete Umsetzungsschritte …“, Wortlaut aus dem Refinement-Kommentar von #1048. Begründung: Die Ursache liegt im Design; das Review bestätigte in #969 gerade die Übereinstimmung mit dem fehlerhaften Refinement.
- Verworfen: Prüfung im `code-review` (zu spät, prüft gegen das Refinement).
- Spec: neue ADDED-Anforderung (381 Zeichen) statt MODIFIED von „Designphase und belegte Refinement-Bereitschaft“, die bereits 450 Zeichen hat und sonst über 500 käme.

## Risks / Trade-offs

Die Designphase wird um einen Punkt länger; der Punkt ist kurz und mit Beispiel belegt.
