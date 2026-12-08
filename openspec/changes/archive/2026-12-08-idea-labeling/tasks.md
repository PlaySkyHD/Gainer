# Tasks

## 1. Regeln anpassen

- [x] 1.1 In `.agents/skills/create-idea/SKILL.md` Schritt 5 durch die Kennzeichnung mit Titelpräfix „Idee: “ und Label `enhancement` ersetzen, ohne Label `idea` und ohne Meldung über ein fehlendes Label. Prüfung: `git grep -n 'Label \`idea\`' -- .agents` liefert keinen Treffer, der ein vorhandenes Label `idea` voraussetzt; Schritt 5 nennt „Idee: “, `enhancement` und „kein fehlendes Label melden“.
- [x] 1.2 In `.agents/skills/refinement/SKILL.md` Schritt 7 nach dem Satz zu `publish_issue_body.py` das Entfernen des Präfixes „Idee: “ samt `gh issue edit <n> --repo <repo> --title <titel>` und erneutem Lesen ergänzen. Prüfung: `git grep -n 'Idee: ' -- .agents/skills/refinement/SKILL.md` zeigt den Satz in Schritt 7.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate idea-labeling --strict` grün; Anforderungstext ohne Szenarien unter 500 Zeichen.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
