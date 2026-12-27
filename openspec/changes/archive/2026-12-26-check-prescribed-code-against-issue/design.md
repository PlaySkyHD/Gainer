# Design

## Context

Der Punkt „Geordnete Umsetzungsschritte“ in `refinement-readiness.md` nennt für fertigen Code nur die Sonar-Liste (#1267). Die sechs Tests aus #1283 waren grün, weil sie die beiden verletzten Fälle nicht enthielten.

## Goals / Non-Goals

**Goals:** Verstöße des vorgegebenen Codes gegen das eigene Issue vor `ready` finden.

**Non-Goals:** Exit-Code-Regel für alle Skripte, Nachweistabelle im Issue, automatische Prüfung.

## Decisions

- **Vorhandenen Satz schärfen** statt einen Punkt anzuhängen: zuerst die Zusagen, danach für Python und Shell zusätzlich die Sonar-Liste.
- **Für jede Sprache:** Der Abgleich hängt nicht von Python oder Shell ab.
- **Exit-Code nur als Beispiel:** Beide Fehler folgen aus einer Pflicht, die an jeder Ausgabe und auf jedem Fehlerweg gilt.
- **Eigene Anforderung** neben „Vorgegebener Code gegen die Sonar-Liste im Refinement“, die unverändert bleibt.
- **Verworfen:** Regel in `agent-config.instructions.md` (gälte auch für Skripte, die bewusst nur bestimmte Ausnahmen abfangen) und in `refine-issue`, `implement-issue` oder `code-review` (verweisen bereits auf `refinement-readiness.md` oder greifen erst nach der Umsetzung).

## Risks / Trade-offs

- Mehr Text in einer Datei, die jedes Refinement liest → ein geschärfter Satz, 305 Zeichen.
