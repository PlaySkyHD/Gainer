## Context

`refine-issue` (L2) darf laut Abhängigkeitsregel und `scripts/check_skill_layers.py` nicht auf `refinement/SKILL.md` (L3) verlinken. Beide verlinken bereits die Referenz `refinement-readiness.md`.

## Decisions

- Regel genau einmal in `refinement-readiness.md`; beide Skills verlinken den Anker `#bestand-vor-der-ersten-produktfrage`. Verworfen: Regel in `refinement/SKILL.md` mit Verweis aus `refine-issue` (Schichtverstoß); Regel doppelt ausschreiben (Drift).
- Schritt 4 (agentic) in `refinement/SKILL.md` bleibt unverändert; der Abschnitt nennt agentic selbst.

## Risks / Trade-offs

Keine; reine Verhaltensregel ohne Laufzeitwirkung.
