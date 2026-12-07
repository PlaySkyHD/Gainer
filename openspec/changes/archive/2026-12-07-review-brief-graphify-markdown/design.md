# Design

## Kontext

`review_brief.py` erzeugt den Brief jeder Review-Runde. Der Abschnitt „Werkzeuge“ aus `tooling_section()` verlangt `graphify query` vor grep oder dem Lesen von Quelldateien. `CLAUDE.md` und der SessionStart-Hinweis nehmen seit #738 reine Markdown-Fragen davon aus. Laut Refinement von #744 ist `review_brief.py` die einzige verbliebene Stelle unter `.agents/` ohne diese Ausnahme; `retro/SKILL.md` betrifft ausdrücklich den Abgleich gegen Code.

## Entscheidungen

- **Ausnahme in derselben Zeile.** Die graphify-Zeile bleibt eine einzige Aufzählungszeile; der Satz zur Ausnahme folgt direkt auf die bestehende Regel, damit der Reviewer beides zusammen liest.
- **ADDED statt MODIFIED.** Die Anforderung „Graph-Navigation nur für Code“ hat bereits 453 Zeichen; eine weitere Pflicht brächte sie über 500. Nach `implement-issue` wird die neue Pflicht eine eigene Anforderung „Graph-Hinweis im Review-Brief“.
- **Test über `main(argv)` im Testprozess.** Der neue Test nutzt den vorhandenen Helfer `brief()`, damit Coverage die geänderte Zeile erfasst.

## Risiken

Keine nennenswerten; reine Textänderung im erzeugten Brief.
