# Tasks

## 1. Sammelskript

- [x] 1.1 Tests in `tests/skills/test_collect_release_changes.py` für `pendingVerifications` schreiben (NOTE-Präfix, Ergebniszeile schließt, Merge vor `lastTag` → `inTarget: true`, nicht im Ziel → `false`, ungültige SHA verworfen, unbekannte SHA → `knownCommit: false`, Paginierung, Suchfehler → Exit ≠ 0) und rot sehen; Prüfung `python3 -m unittest tests.skills.test_collect_release_changes`
- [x] 1.2 `pendingVerifications` in `collect_release_changes.py` umsetzen; Tests grün, Coverage neuer Zeilen ≥ 80 % wie Schritt „Python tests with coverage“ in `ci.yml`, `scripts/lint.sh` grün

- [x] 1.3 Nur Kommentare mit `author_association` `OWNER`, `MEMBER` oder `COLLABORATOR` werten (Review-Befund); Test: Ergebniszeile und offene Markierung eines Fremden ändern nichts, `python3 -m unittest tests.skills.test_collect_release_changes`

## 2. Skills

- [x] 2.1 `pr-delivery/SKILL.md` Schritt 9 schreibt die Markierung mit voller Merge-SHA vor, `refinement-readiness.md` verweist auf Markierung und Release; Prüfung `git grep -n "Nachweis nach Merge: offen (wartet auf Release, Merge" -- .agents` findet pr-delivery, release und Skript
- [x] 2.2 `release/SKILL.md` Schritt 1 und 4 (Anzeige) und neuer Schritt 8 (lesend ausführen und kommentieren, sonst Betreiberaufgabe, nie ungeprüft schließen); Prüfung Skill-Tests unter `tests/skills` und `check_skill_layers`

## 3. Migration

- [x] 3.1 Suche `"Nachweis nach Merge" in:comments is:issue` wiederholen, je noch offenem Fall Kommentar mit neuer Markierung anlegen; Prüfung `collect_release_changes.py --target origin/main | jq '.pendingVerifications[] | select(.inTarget) | .issue'` listet die Fälle

## Workflow follow-up

- Change archivieren, `openspec validate --specs --strict`, `graphify update .`, PR.
