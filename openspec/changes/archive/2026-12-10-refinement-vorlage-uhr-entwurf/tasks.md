## 1. Vorlage

- [x] 1.1 Test `WatchDraftTemplateTests` in `tests/skills/test_watch_draft_template.py`: liest `.agents/skills/apple-design/references/watch-draft.html` mit `html.parser`. Prüft, dass die Datei mit `<!doctype html>` beginnt und der erste Kommentar „diese Datei kopieren“, „Klassen nicht neu erfinden“, `--screenshot=`, `--window-size=1400,`, `file://` und „nur das Fenster“ enthält; dass es keine `<script>`- und `<link>`-Elemente, keine `src`- oder `href`-Attribute und kein `url(` oder `@import` gibt; dass der erste `:root`-Block alle Farbtöne aus #848 mit ihren Werten enthält und die Seite einen Dunkelmodus hat; dass `.watch` 200 × 244 px, Rundung 44 px und Rand `6px solid #2c2c2e` hat; dass alle Klassen aus #848 im CSS stehen und jede im Markup verwendete Klasse im CSS definiert ist; dass es genau zwei `figure` mit je einer `.watch` und einer `figcaption` gibt, deren Titel „1 · Satz bereit“ und „2 · Cardio läuft“ lauten. Prüfung: Test rot vor 1.2.
- [x] 1.2 Vorlage `watch-draft.html` anlegen: Farbtöne, Klassen und Beispielansichten aus den Entwürfen zu #821 und #832 nach design.md, Kommentar in Zeile 2. Prüfung: Test aus 1.1 grün; Chrome headless rendert die Seite mit `--window-size=1400,<Seitenhöhe>` vollständig, beide Ansichten sichtbar.

## 2. Verweis

- [x] 2.1 Test `RefinementReadinessWatchTemplateTests` in derselben Datei: findet in `refinement-readiness.md` genau einen Punkt, der mit „- Bei UI-Entscheidungen“ beginnt, prüft darin „(eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau; für Apple-Watch-Ansichten die Vorlage `apple-design/references/watch-draft.html` kopieren)“ und dass der Pfad relativ zur Readiness-Datei auf die Vorlage zeigt. Prüfung: Test rot vor 2.2.
- [x] 2.2 `refinement-readiness.md` Z. 24: Zusatz vor der schließenden Klammer einfügen. Prüfung: Test aus 2.1 grün, `tests/skills/test_refinement_draft_labels.py` bleibt grün.

## 3. Validierung

- [x] 3.1 `openspec validate refinement-vorlage-uhr-entwurf --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
