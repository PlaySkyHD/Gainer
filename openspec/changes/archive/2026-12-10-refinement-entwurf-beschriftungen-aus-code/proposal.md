## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` zeigten die visuellen Entwürfe (HTML-Seite mit PNG) zu #824 und #823 bestehende Bildschirme mit Beschriftungen, die es in der App nicht gibt: erfundene Abschnitte in der Ansicht „Mehr“ statt der Abschnitte aus `mobile_shell.dart`, im Cardio-Start-Sheet eine Liste „Sportart“ und „Gerät“ als Pulsquelle, obwohl „Gerät“ dort die Sportart wählt, und in den Cardio-Einstellungen einen Abschnitt „Ansagen“ statt „Sprache“. Aufgefallen ist das erst nach dem Rendern; jeder Fund kostete eine Korrektur und ein erneutes Rendern (#846). Ein Nutzer, der den Entwurf bestätigt, hätte sonst eine Oberfläche bestätigt, die vom Ist abweicht. `refinement-readiness.md` verlangt den Entwurf, sagt aber nicht, woher die Beschriftungen bestehender Bildschirme kommen.

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt „Bei UI-Entscheidungen …“ im Abschnitt „Designphase im Refinement“: Nach dem Satz „Bei räumlich oder interaktiv unklarer Gestaltung eine passende Skizze, einen Ablauf oder eine bestehende Designreferenz ergänzen.“ folgt die Regel, dass Titel, Abschnitte und Zeilen eines bestehenden Bildschirms oder Sheets im Entwurf aus dessen Code stammen, mit dem Suchbefehl `git grep -n -E "title: '|header: '|label: '" origin/main -- <datei>`; neue Elemente sind im Entwurf als neu erkennbar.
- Neuer Test `tests/skills/test_refinement_draft_labels.py`, der Ort, Inhalt und Suchmuster des Satzes prüft.

Non-Goals: keine Änderung an `refinement/SKILL.md`, an `refine-issue` oder an den bestehenden Anforderungen „Visueller Entwurf im hybrid-Refinement“ und „Bestätigter Entwurf als Text im Issue“ (#840). Keine Vorlage für Entwürfe (#848). Keine automatische Prüfung, ob ein Entwurf die Beschriftungen tatsächlich übernimmt. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Ein Entwurf übernimmt die Beschriftungen bestehender Bildschirme aus deren Code und kennzeichnet neue Elemente.

## Impact

Nur `.agents/skills/refinement-readiness.md` und der neue Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht.
