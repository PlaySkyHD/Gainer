## ADDED Requirements

### Requirement: Retro prüft Skill-Schichten bei Verweisen auf SKILL.md
Lässt ein Retro-Vorschlag ein `SKILL.md` oder eine Referenzdatei unter `.agents/skills/` auf Schritte in einem anderen `SKILL.md` verweisen, SHALL `retro` in Schritt 4 `layers.json` prüfen: Der verlinkende Skill, bei einer Referenz jeder Skill, der sie verlinkt, muss das Ziel in `calls` führen. Sonst SHALL der Vorschlag die Schritte in eine Referenzdatei legen. Ein reiner Einordnungsverweis ist kein Aufruf.

#### Scenario: Referenzdatei verweist auf ein nicht aufgerufenes SKILL.md
- **GIVEN** ein Retro-Vorschlag will aus `.agents/skills/refinement-readiness.md` auf `file-pr/SKILL.md` verweisen, damit das Refinement dessen Upload-Schritte nutzt
- **AND** weder `refine-issue` noch `refinement`, die die Referenz verlinken, führen `file-pr` in `calls`
- **WHEN** retro den Vorschlag in Schritt 4 prüft
- **THEN** legt der Vorschlag die gemeinsamen Schritte in eine Referenzdatei unter `.agents/skills/` und verlinkt diese statt `file-pr/SKILL.md`

#### Scenario: Rücksprung von L2 auf L3
- **GIVEN** ein Retro-Vorschlag will aus `refine-issue/SKILL.md` (L2) auf `refinement/SKILL.md` (L3) verweisen und fordert zugleich, dass `python3 scripts/check_skill_layers.py` grün bleibt
- **WHEN** retro den Vorschlag in Schritt 4 gegen `layers.json` prüft
- **THEN** nennt das Issue den Schichtverstoß und verlegt die Regel in eine gemeinsame Referenzdatei, statt den Check als grün zu fordern
