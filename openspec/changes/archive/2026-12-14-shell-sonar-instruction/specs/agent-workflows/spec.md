## ADDED Requirements

### Requirement: Shell-Instruction nennt Sonar-Shell-Regeln
Eine eigene Instruction für Shell-Skripte SHALL bei jedem `*.sh` laden (`paths:` als Block-Liste), den Sonar-Umfang (alle `*.sh` außer unter `apps/**`) nennen und `shell:S7679`, `shell:S131`, `shell:S6506`, `shell:S7688` und `shell:S1066` je mit Abhilfe sowie `scripts/lint.sh` nennen. `agent-config.instructions.md` SHALL die Shell-Regeln nicht wiederholen, sondern auf diese Instruction verweisen.

#### Scenario: Review-Brief für ein geändertes Deploy-Skript
- **GIVEN** ein Diff ändert `deploy/scripts/restore.sh`
- **WHEN** der Agent den Review-Brief mit `review_brief.py` erzeugt
- **THEN** führt der Brief `.agents/instructions/shell.instructions.md` als Pflicht-Instruction

#### Scenario: Review-Brief ohne Shell-Skript
- **GIVEN** ein Diff ändert nur `src/Gainer.Api/Program.cs`
- **WHEN** der Agent den Review-Brief erzeugt
- **THEN** führt der Brief `shell.instructions.md` nicht als Pflicht-Instruction

#### Scenario: Shell-Regeln stehen an einer Stelle
- **GIVEN** der Stand nach dem Change
- **WHEN** der Agent `git grep -n 'shell:S' -- .agents/instructions` ausführt
- **THEN** treffen nur Zeilen in `shell.instructions.md`, und `agent-config.instructions.md` verweist auf `shell.instructions.md`
