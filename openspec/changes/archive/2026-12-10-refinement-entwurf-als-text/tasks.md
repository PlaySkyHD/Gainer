## 1. Regel

- [x] 1.1 Test `RefinementDraftTextTests` in `tests/skills/test_refinement_draft_text.py`: findet in `refinement-readiness.md` genau einen Punkt, der mit „- Bei UI-Entscheidungen“ beginnt. Prüft, dass direkt nach „… die Bestätigung des Nutzers mit Datum unter den Entscheidungen festhalten.“ die neue Regel steht, mit „vollständig in Text“, „je Ansicht Zustand, sichtbare Texte, Beispielwerte, große Schrift und VoiceOver“, „Lokale Entwurfsdateien erreicht die Delivery nicht“ und „ein Bild im Issue ergänzt die Beschreibung höchstens“. Prüft außerdem, dass der Satz zu agentic („Agentic erzeugt keinen Entwurf als Ersatz …“) danach im selben Punkt bleibt. Prüfung: Test rot vor 1.2.
- [x] 1.2 `refinement-readiness.md` Z. 24: nach „… mit Datum unter den Entscheidungen festhalten.“ den Satz aus #840 einfügen. Prüfung: Test aus 1.1 grün.

## 2. Validierung

- [x] 2.1 `openspec validate refinement-entwurf-als-text --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
