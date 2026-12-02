---
description: 'Skills, Instructions und Helferskripte der Agents.'
applyTo: '.agents/**,.claude/**,scripts/**,tests/skills/**'
paths:
  - ".agents/**"
  - ".claude/**"
  - "scripts/**"
  - "tests/skills/**"
---

# Agent-Konfiguration

- Quelle ist `.agents/`. `.claude/skills/<name>` und `.claude/rules/<name>.md` sind relative Symlinks darauf, nie Kopien. Skill-Schichten: `.agents/skills/architecture.md`.
- Neuer Skill: `.agents/skills/<name>/SKILL.md` anlegen, Ordnername gleich `name:` im Frontmatter, dann `ln -s ../../.agents/skills/<name> .claude/skills/<name>`.
- Neue Instruction: `.agents/instructions/<name>.instructions.md` mit `applyTo` (Copilot) und `paths:` (Claude) im Frontmatter, dann `ln -s ../../.agents/instructions/<name>.instructions.md .claude/rules/<name>.md`. Ohne `paths:` lädt Claude die Regel in jede Sitzung.
- Eine Regel gehört dorthin, wo sie bei Bedarf geladen wird: in den Skill, der den Schritt ausführt, in eine Instruction mit `paths:` für die betroffenen Dateien oder in eine automatische Prüfung. Es gibt keine global gelesene Lessons-Datei; `CLAUDE.md` enthält nur Verweise.
- Regeln und Skills gelten für alle Mitwirkenden: keine Host-Pfade, keine Schritte für eine bestimmte Maschine oder Agent-Umgebung (z. B. `sg docker`, Speicherplatz, Shell-Eigenheiten eines Harness). Solche Einrichtung gehört in die eigene Umgebung, nicht ins Repo.
- Instructions beschreiben Gainer-Konventionen in wenigen Zeilen. Keine allgemeinen Vorlagen aus anderen Projekten übernehmen.
- Sonar (`playskyhd_gainer_backend`) analysiert auch `scripts/**`, `.agents/skills/*/scripts/*.py` und `tests/skills/*.py`, lokal meldet nichts diese Befunde:
  - S3776: kognitive Komplexität je Funktion höchstens 15. Lange Parser-Schleifen und `main` in Handler-Funktionen aufteilen.
  - `python:S5778`: genau ein möglicherweise werfender Aufruf je `assertRaises`-Block. Fixtures und Argumente vor dem `with` in Variablen bauen.
