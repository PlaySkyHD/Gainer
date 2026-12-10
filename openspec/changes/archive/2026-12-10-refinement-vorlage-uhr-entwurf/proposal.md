## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` verlangte der Auftrag zu #832 einen Uhr-Entwurf „im Stil der Uhr-Entwürfe aus #821“. Eine Vorlage dafür gibt es im Repository nicht; der Entwurf zu #821 war nur noch im zufällig erhaltenen Scratchpad des früheren Laufs zu finden, und daraus wurden rund 80 Zeilen CSS kopiert (#848). Ohne dieses Scratchpad hätte ein Agent den Stil aus dem Bild nachgebaut, und die Uhr-Entwürfe zweier Issues sähen unterschiedlich aus. Außerdem brauchte das PNG drei Renderläufe, weil nirgends steht, dass Chrome headless nur das Fenster aufnimmt.

## What Changes

- Neue Datei `.agents/skills/apple-design/references/watch-draft.html`: eigenständige Seite ohne externe Dateien mit dem Uhrraster der Entwürfe zu #821 und #832. Farbtöne auf `:root` (Seite hell und dunkel, Uhr immer dunkel), die Klassen für Uhrrahmen, Kopfzeile, Satzpunkte, Hauptbereich, Wertfelder, Knöpfe, Fußzeile, Statuszeile, Seitenpunkte, Zonenband und abgedunkelten Zustand, je eine Beispielansicht „Satz bereit“ und „Cardio läuft“ mit `figcaption`. Ein Kommentar am Dateianfang sagt, dass neue Uhr-Entwürfe diese Datei kopieren und ihre Klassen verwenden, und wie das PNG der ganzen Seite entsteht.
- `.agents/skills/refinement-readiness.md`, Punkt „Bei UI-Entscheidungen …“: In der Klammer zum visuellen Entwurf steht zusätzlich, dass für Apple-Watch-Ansichten die Vorlage `apple-design/references/watch-draft.html` kopiert wird.
- Neuer Test `tests/skills/test_watch_draft_template.py` für Vorlage und Verweis.

Non-Goals: keine Vorlage für iPhone-Bildschirme, keine Änderung an `refinement/SKILL.md`, `refine-issue` oder `apple-design/SKILL.md`, keine Änderung der Anforderungen „Visueller Entwurf im hybrid-Refinement“, „Bestätigter Entwurf als Text im Issue“ (#840) und „Beschriftungen bestehender Bildschirme im Entwurf“ (#846). Die Beispielansichten treffen keine Produktentscheidung für die Watch-App. Kein Skript, das Entwürfe rendert oder prüft. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Uhr-Entwürfe im Refinement entstehen aus einer gepflegten Vorlage mit Anleitung für das PNG der ganzen Seite.

## Impact

Nur die neue Vorlage, ein Satzteil in `.agents/skills/refinement-readiness.md` und der neue Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht. Sonar analysiert die neue HTML-Datei mit, weil `.agents/skills/**` im Scope der Backend-Analyse liegt.
