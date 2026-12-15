# Design

## Context

Punkt **Nichtverfügbarkeit** in `code-review/SKILL.md` belegt Codex als nicht verfügbar, wenn kein Codex-Provider mit `canRunCrossProviderChildTask: true` im Katalog steht. Bei einem Timeout der Statusprüfung meldet der Katalog `false` mit der Einschränkung „Timed out while checking Codex app-server provider status.“, die Modellliste bleibt vollständig. In drei ausgewerteten Läufen startete `delegate_task` trotzdem 16-mal; zweimal lehnte es sofort mit `provider_unavailable` ab. Der Katalogwert belegt in diesem Fall also nichts, erst der Startversuch entscheidet.

## Goals / Non-Goals

**Goals:**
- Ein reiner Timeout der Statusprüfung führt je Runde zu genau einem Codex-Startversuch.
- Ergebnis ist ein Codex-Review oder ein Beleg der Nichtverfügbarkeit; `merge-gate.md` bleibt gültig.

**Non-Goals:**
- Andere Katalog-Einschränkungen, Änderungen am T3-Katalog, `review_brief.py`.

## Decisions

- **Nur die Timeout-Einschränkung als einzige Einschränkung öffnet den Versuch.** Nur dieser Fall ist belegt. Verworfen: jede Einschränkung probieren (etwa „Provider instance is disabled.“ startet nie).
- **Genau ein Versuch je Runde, kein zweiter nach Ablehnung.** Eine Startablehnung ist ein sofortiger, harter Beleg; die Wiederholung aus #1088 gilt nur für ein Nutzungslimit mit Reset-Uhrzeit eines gestarteten Tasks und bleibt unverändert.
- **Keine neue `clientRequestId`.** Der Versuch ist der normale Start der Runde (`review-<issue>-codex-round<n>`).
- Verworfen: den Katalog vor dem Start erneut abfragen. Der Timeout hängt am Statusabruf selbst; der Startversuch ist billiger und eindeutig.

## Risks / Trade-offs

- Ein abgelehnter Start kostet einen Aufruf je Runde → vernachlässigbar, die Ablehnung kommt sofort.
