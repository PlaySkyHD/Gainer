## 1. Skill

- [x] 1.1 file-pr beschreibt vor dem Anlegen Issue-Zuordnung, `Issue: #<n>`-Verweis, Verknüpfung per `issue_linkage.py link` , Hinweis auf schließende Links und Abwarten/Neustart des Check-Laufs am Head.
- [x] 1.2 file-pr deklariert create-issue und den Helfer in den Metadaten; Registry über `check_skill_layers.py --write-registry` neu erzeugt.

## 2. Validierung

- [x] 2.1 `check_skill_layers.py`, Skill-Tests unter `tests/skills` und `openspec validate --strict` grün; Change im selben PR archivieren.
