# Tasks

## 1. Regressionstest

- [x] 1.1 Fixture `tests/skills/fixtures/gitar/approved_dependencies_pr692.md` aus dem echten Kommentar (PR #692, issuecomment-7441501215) anlegen und in `GitarCommentTests` den Fall „sonst grüner Snapshot → Info, ready, Exit 0, kein `--since`-Hinweis“ ergänzen; Rot vor dem Fix belegen.

## 2. Implementierung

- [x] 2.1 `verification_reason()` in `scripts/pr_wait.py` um den kontextgebundenen Dependencies-Teil erweitern (Helfer, Muster, Elternbadge mit übereinstimmender Gesamtzahl); Modul-Docstring ergänzen. Test: Regressionstest aus 1.1 grün.
- [x] 2.2 Positive Varianten (andere Gesamtzahl, `0/0`) und tabellengetriebene Gegenfälle (geprüfter Zähler im Eltern- oder Kindbadge, widersprüchliche Zähler, Paketzeile ohne `Not checked`, Befundstatus/-symbol, Zusatztext, unbekannter Unterabschnitt, Dependency-Text im falschen Teil, Elternbadge ohne Dependencies-Teil, verdeckter Problemabschnitt) sowie fremder Autor, Inline, ohne Review-Begründung, Spinner, laufender/fehlgeschlagener Check in `GitarCommentTests` testen.

## 3. Prüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p test_pr_wait.py`, vollständige Skill-Testsuite und `python3 scripts/check_skill_layers.py` grün.
- [x] 3.2 Spec-Delta, Docstring und Implementierung abgleichen; `openspec validate pr-wait-unchecked-dependencies --strict` grün.
