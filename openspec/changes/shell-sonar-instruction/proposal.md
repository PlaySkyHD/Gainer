# Proposal

## Why

Sonar (`playskyhd_gainer_backend`) analysiert jedes `*.sh` außer unter `apps/**` und meldet Shell-Regeln, die lokal kein Werkzeug findet, auch shellcheck nicht. In PR #796 hielt das Gate an `shell:S7679` in `deploy/scripts/deploy-release.sh` an und kostete eine zusätzliche Review-Runde (#797). Der Shell-Punkt der Sonar-Liste steht nur in `agent-config.instructions.md`, die bei `deploy/**`, `.githooks/**` und `tests/mcp-skill-evals/**` nicht lädt.

## What Changes

- Neue Instruction `.agents/instructions/shell.instructions.md` mit `paths:` als Block-Liste `"**/*.sh"`: Sonar-Umfang und die beobachteten Regeln `shell:S7679`, `shell:S131`, `shell:S6506`, `shell:S7688`, `shell:S1066` je mit Abhilfe, dazu `scripts/lint.sh`.
- Symlink `.claude/rules/shell.md` auf die Instruction.
- `agent-config.instructions.md`: Der Shell-Punkt der Sonar-Liste verweist nur noch auf `shell.instructions.md`.
- `repository.instructions.md`: Der Sonar-Satz verweist auf `shell.instructions.md`.
- Tests in `tests/skills/test_review_brief.py`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Shell-Instruction nennt Sonar-Shell-Regeln“.

## Impact

- Betroffen: `.agents/instructions/shell.instructions.md` (neu), `.claude/rules/shell.md` (neu), `.agents/instructions/agent-config.instructions.md`, `.agents/instructions/repository.instructions.md`, `tests/skills/test_review_brief.py`. Keine APIs, Datenmodelle oder Backend-Komponenten; keine Produktfunktion, daher keine Zuordnung zur Kernjourney.
- Security: keine Auswirkung. Breaking Changes: keine.
- Non-Goals: Änderungen an Shell-Skripten, am Sonar-Profil oder an `sonar.exclusions`, an `scripts/lint.sh` und an `review_brief.py`; nicht alle 23 aktiven Regeln aufzählen, nur die beobachteten. `python:S1192` (#872) und `scripts/check_shared_swift.sh` (#902) bleiben eigene Issues.
