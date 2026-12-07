# Design

## Kontext

Der SessionStart-Hook baut den Graph mit `graphify extract . --code-only --no-cluster --max-workers 2`; `graphify update .` arbeitet AST-only. Markdown erzeugt keine Knoten. Zwei Stellen lenken Agenten trotzdem für jede Frage auf `graphify query`: die Regel in `CLAUDE.md` und der Satz „Zur Navigation graphify query verwenden.“ in `report()` des Hooks, der bei jedem Sessionstart als `additionalContext` erscheint. Eine dritte Stelle entstand nach dem Refinement mit #736: Der Abschnitt „Werkzeuge“ in `.agents/skills/code-review/scripts/review_brief.py` verlangt ebenfalls `graphify query` vor grep. Sie liegt außerhalb des refinten Scopes dieses Changes und wird als eigenes Issue nachgezogen.

## Entscheidungen

- **Ausnahme statt Graph-Erweiterung.** Markdown in den Graph aufzunehmen bräuchte eine semantische Extraktion mit LLM-Kosten und längerer Laufzeit und würde den Code-only-Vertrag des SessionStart-Hooks ändern. Eine Ausnahme für reine Markdown-Fragen behebt die Fehlleitung ohne diese Kosten.
- **Gemischte Fragen bleiben bei „query zuerst“.** Nur wenn die Antwort ausschließlich in Markdown liegt, ist der Graph nutzlos; sobald Code beteiligt ist, liefert er weiter den kleineren Ausschnitt.
- **Neue Zeile hinter der bestehenden Regel.** Die Regel „query zuerst“ bleibt im Wortlaut gleich; die Ausnahme steht als eigene Zeile direkt dahinter. Der Text bleibt maschinenneutral (keine Host-Pfade).
- **Hook-Text als Teil des Vertrags testen.** Der Erfolgs-Hinweis bekommt einen Test, damit er nicht unbemerkt zur alten Fassung zurückkehrt. Die Warnmeldung bleibt unverändert und wird ebenfalls geprüft.
- **Upstream-Skill bleibt unverändert.** `.agents/skills/graphify/SKILL.md` beschreibt das Werkzeug allgemein und ist die gemeinsame Upstream-Quelle.

## Risiken

- `graphify claude install` könnte den Abschnitt in `CLAUDE.md` neu schreiben und die Ausnahme verlieren. Das betrifft die bestehenden Handanpassungen gleichermaßen und ist nicht Teil dieses Changes.
