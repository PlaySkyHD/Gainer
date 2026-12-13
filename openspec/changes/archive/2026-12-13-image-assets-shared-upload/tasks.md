# Tasks

## 1. Referenz und Verweise

- [x] 1.1 `.agents/skills/image-assets.md` aus `file-pr/SKILL.md` (Öffentlichkeit, Upload-Block, Einbindung) erstellen, `branch` durch `folder` ersetzen, beide Ordnerformen nennen
- [x] 1.2 `file-pr/SKILL.md` Abschnitt „Screenshots“ kürzen und auf `../image-assets.md` mit dem PR-Branchnamen als Ordner verweisen
- [x] 1.3 `refinement-readiness.md` UI-Punkt um den Upload-Satz ergänzen (ausdrücklicher Nutzerwunsch, Ordner `issue-<nummer>`, Prüfung auf echte Daten)
- [x] 1.4 `babysit-pr/SKILL.md`: Orientierungsverweis auf `../image-assets.md`

## 2. Prüfungen

- [x] 2.1 `git grep -n 'refs/heads/pr-assets' -- .agents` trifft nur `image-assets.md`; kein Link von `refinement-readiness.md` auf `file-pr/SKILL.md`
- [x] 2.2 Upload-Block aus `image-assets.md` mit `bash -n` syntaktisch prüfen (kein Push)
- [x] 2.3 `openspec validate image-assets-shared-upload --strict` und `openspec validate --specs --strict` grün
- [x] 2.4 `python3 scripts/check_skill_layers.py` und `tests/skills` (423 Tests) lokal grün; `scripts/lint.sh` lokal ohne Werkzeuge (keine Python-, Shell- oder Workflow-Änderung), Job `lint` der PR-CI belegt es
