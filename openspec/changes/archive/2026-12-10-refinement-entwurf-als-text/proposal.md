## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` lagen die bestätigten visuellen Entwürfe zu #815, #820, #821 und #804 (je eine HTML-Seite mit PNG) nur im lokalen Scratchpad. Die Issue-Entwürfe verwiesen darauf nur mit Dateinamen, etwa „Entwurf `sets-804.html`“. Eine spätere Delivery erreicht diese Dateien nicht. Der Koordinator musste die übliche Form in älteren Issues (#819, #789) suchen und alle vier Bodies sowie #831 auf eine Textbeschreibung je Ansicht umstellen (#840). `refinement-readiness.md` verlangt, den Entwurf zu zeigen und die Bestätigung zu datieren, sagt aber nicht, wie der bestätigte Entwurf ins Issue kommt.

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt „Bei UI-Entscheidungen …“ im Abschnitt „Designphase im Refinement“: Nach dem Satz zur datierten Bestätigung des Nutzers folgt die Regel, dass der veröffentlichte Auftrag den bestätigten Entwurf vollständig in Text beschreibt, je Ansicht mit Zustand, sichtbaren Texten, Beispielwerten, großer Schrift und VoiceOver. Lokale Entwurfsdateien reichen nicht, ein Bild im Issue ergänzt die Beschreibung höchstens.
- Neuer Test `tests/skills/test_refinement_draft_text.py`, der Ort und Inhalt des Satzes prüft.

Non-Goals: keine Änderung an `refinement/SKILL.md`, an `refine-issue` oder an der bestehenden Anforderung „Visueller Entwurf im hybrid-Refinement“. Keine Vorlage für Entwürfe (#848) und keine Regel zu Beschriftungen bestehender Bildschirme (#846). Keine automatische Prüfung der Vollständigkeit. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Das veröffentlichte Refinement beschreibt einen bestätigten visuellen Entwurf vollständig in Text; lokale Entwurfsdateien genügen nicht.

## Impact

Nur `.agents/skills/refinement-readiness.md` und der neue Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht.
