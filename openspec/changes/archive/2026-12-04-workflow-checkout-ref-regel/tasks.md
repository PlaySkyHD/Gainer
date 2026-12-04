# Tasks

## 1. Test

- [x] 1.1 `tests/skills/test_workflow_checkout_refs.py` mit eingebetteten Beispiel-Workflows: ungeprüftes `inputs.ref`, Prüfung nach dem Checkout, `needs`-Output ohne main-Prüfung schlagen fehl; nur-`pull_request`, `ref: main` und beide Vorbildmuster bestehen; vorher rot gesehen (fehlende Prüffunktion).
- [x] 1.2 Test gegen alle `.github/workflows/*.yml` grün; Gegenprobe im Test: `mobile.yml` ohne `compare/main...` und `deploy.yml` ohne `merge-base --is-ancestor` schlagen fehl.

## 2. Regel

- [x] 2.1 Regel in `.agents/instructions/repository.instructions.md`, Abschnitt „Workflows“, mit beiden Vorbildern, CodeQL-Vorhersage und Umgang mit dem Alert; geprüft durch `git grep -n -E 'inputs\.ref|cache-poisoning' -- .agents` ohne abweichende Beschreibung.

## 3. Prüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
