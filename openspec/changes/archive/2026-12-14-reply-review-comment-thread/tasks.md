# Tasks

## 1. Skript und Test

- [x] 1.1 `tests/skills/test_reply_review_comment.py`: Tests für Thread-Bindung bei zwei offenen Threads, gescheiterte Antwort (Exception und fehlende `html_url`), kein und mehrdeutiger Thread, Paginierung über zwei Seiten, bereits gelösten Thread, ungültige Eingaben und Body-Datei außerhalb erlaubter Verzeichnisse ohne API-Aufruf; Prüfung: Tests rot ohne Skript
- [x] 1.2 `.agents/skills/leaving-pr-comments/scripts/reply_review_comment.py` nach Design aus #909 mit `github_api.request`/`graphql`/`diagnostic`; Prüfung: `python3 -m unittest tests.skills.test_reply_review_comment` grün, Coverage der neuen Zeilen ≥ 80 % wie im CI-Job `lint`

## 2. Skill

- [x] 2.1 `leaving-pr-comments/SKILL.md`: `direct_scripts` mit dem Skript, Skriptaufruf statt des alleinigen Satzes zum Auflösen, Herkunftszeile „layer contract and the reply script“; Prüfung: `python3 scripts/check_skill_layers.py` grün

## 3. Prüfungen

- [x] 3.1 `tools/openspec/node_modules/.bin/openspec validate reply-review-comment-thread --strict` grün; `python3 -m unittest discover -s tests/skills -p 'test_*.py'` mit Coverage grün; `scripts/lint.sh` grün
- [x] 3.2 Nach Archivierung `tools/openspec/node_modules/.bin/openspec validate --specs --strict` grün
