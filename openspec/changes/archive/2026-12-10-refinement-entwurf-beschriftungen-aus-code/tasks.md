## 1. Regel

- [x] 1.1 Test `RefinementDraftLabelsTests` in `tests/skills/test_refinement_draft_labels.py`: findet in `refinement-readiness.md` genau einen Punkt, der mit „- Bei UI-Entscheidungen“ beginnt. Prüft, dass direkt nach „… eine bestehende Designreferenz ergänzen.“ die neue Regel steht, mit „bestehenden Bildschirm oder ein bestehendes Sheet“, „Titel, Abschnitte und Zeilen aus dessen Code“, dem Befehl `git grep -n -E "title: '|header: '|label: '" origin/main -- <datei>` und „neue Elemente sind im Entwurf als neu erkennbar“. Prüft, dass „Führt das Issue neue sichtbare Elemente ein“ direkt danach im selben Punkt folgt und dass das Suchmuster aus dem Befehl `title: 'Mehr'`, `header: 'Sprache'` und `label: 'Pro Woche'` trifft, `Text('Mehr')` nicht. Prüfung: Test rot vor 1.2.
- [x] 1.2 `refinement-readiness.md` Z. 24: nach „… eine bestehende Designreferenz ergänzen.“ den Satz aus #846 einfügen. Prüfung: Test aus 1.1 grün.

## 2. Validierung

- [x] 2.1 `openspec validate refinement-entwurf-beschriftungen-aus-code --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
