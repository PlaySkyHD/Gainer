# Design

## Context

`refinement-readiness.md` lesen refine-issue (L2) und refinement (L3). `file-pr` (L2) steht in keiner ihrer `calls`. `architecture.md` verbietet das Laden eines fremden SKILL.md als Verhaltensanweisung; eigene Referenzdateien unter `.agents/skills/` sind keine Skills. `scripts/check_skill_layers.py` prüft nur Links auf `SKILL.md`.

## Goals / Non-Goals

**Goals:** Genau eine Fassung des Upload-Blocks, erreichbar aus PR- und Refinement-Abläufen ohne Schichtverstoß.

**Non-Goals:** Upload als Skript; neue Skill-Kanten.

## Decisions

- Gemeinsame Referenzdatei `image-assets.md` statt Verweis auf `file-pr/SKILL.md#screenshots`. Verworfen: Verweis auf das SKILL.md (Schichtverstoß, für refine-issue Geschwisteraufruf); Kopie des Blocks in die Readiness-Datei (zwei Fassungen laufen auseinander); `file-pr` in `calls` aufnehmen (Refinement soll keinen PR-Skill laden).
- `folder=<ordner>` am Blockanfang ersetzt `branch=$(git branch --show-current)`; Indexpfad, Commit-Nachricht und URL nutzen den Ordner. Sonst bleibt der Block unverändert (eigener Index über `GIT_INDEX_FILE`, Push nach `refs/heads/pr-assets`, Wiederholung bei abgelehntem Push).
- Die Commit-Nachricht lautet `chore: images for <ordner>`, weil auch Entwurfsbilder hochgeladen werden.

## Risks / Trade-offs

- [Agent lädt ein Entwurfsbild ohne Wunsch hoch] → Die Readiness-Regel begrenzt den Upload auf einen ausdrücklichen Nutzerwunsch; agentic erzeugt ohnehin keinen Entwurf.
- [Bild mit echten Daten wird öffentlich] → Prüfpflicht vor dem Upload steht in der Referenz und im Readiness-Satz.
