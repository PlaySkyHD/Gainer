## Why

Mit #709 (Koffein) und #711 (Uhrzeit je Eintrag) liefert Gainer neue Daten über MCP. `fitness-data-principles` wurde nachgezogen, andere ausgelieferte Skills nicht: `supplement-evidence` behauptet, Gainer erfasse kein Koffein, und `macros.md` kennt `localTime` nicht. Assistenten bekommen widersprüchliche Anweisungen (#723). Ursache: Keine Regel verlangt, beim Ändern erfasster Daten oder Tool-Ergebnisse alle Skills zu prüfen.

## What Changes

- `supplement-evidence`: Satz zu erfassten Werten korrigiert (Koffein ja, Vitamine und Mineralstoffe nein); Koffein-Fragen verweisen auf `get_caffeine` und die Koffein-Einstellungen aus `get_profile` und übernehmen die Regeln aus `fitness-data-principles` per Verweis. `references/performance.md` nennt `get_caffeine` im Abschnitt Koffein.
- `nutrition-energy-macros/references/macros.md`: Verteilung des Proteins über den Tag mit `localTime`, Standardzeiten alter Einträge.
- Neuer Eval-Fall `supplement-evidence/caffeine-pre-workout-and-sleep` mit `get_caffeine`.
- `refinement-readiness.md`: Designpunkt „MCP-Skills“ neben dem Datenschutzpunkt; `refine-issue` meldet im Delivery-Readiness-Modus einen fehlenden Nachweis als Lücke.
- `backend.instructions.md` und `code-review.instructions.md`: Prüfregel für alle Skills unter `src/Gainer.Api/Mcp/Skills/`.

## Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Ausgelieferte MCP-Skills bei geänderten Daten oder Tools“.

`ai-connector` bleibt unverändert: Die Korrekturen sind Aussagen über Gainer-Daten und Tool-Verweise, keine neuen Fachfakten („Belege in Fach-Skills“ gilt weiter).

## Impact

Nur Skill-Texte, Eval-Fälle und Agent-Regeln. Kein Code, keine API, keine Migration. Datenschutz nicht betroffen (keine neuen Daten, Empfänger oder Zwecke).
