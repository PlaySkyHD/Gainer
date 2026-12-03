## ADDED Requirements

### Requirement: Retro prüft Vorschläge gegen andere Beschreibungen desselben Ablaufs
Ändert ein Retro-Vorschlag ein Skript, einen Befehl, einen Workflow-Schritt oder eine Konvention, SHALL `retro` jede andere Stelle im Repository finden, die sie beschreibt (`git grep -n <begriff> origin/main -- . ':!openspec/changes/archive'`), den Vorschlag mit ihr abgleichen und widersprechende Stellen in denselben Vorschlag aufnehmen; archivierte OpenSpec-Changes bleiben unverändert.

#### Scenario: Vorschlag zu einem Skript, das ein Skill steuert
- **GIVEN** ein Retro-Vorschlag ändert die Reparaturhinweise von `scripts/pr_wait.py`, und `create-pull-request` beschreibt dieselbe Reparatur
- **WHEN** retro den Vorschlag prüft
- **THEN** findet `git grep -n pr_wait origin/main -- . ':!openspec/changes/archive'` den Skill, und der Vorschlag widerspricht dessen Schritten nicht.

#### Scenario: Regel, die auch ein README beschreibt
- **GIVEN** ein Retro-Vorschlag ändert eine Golden-Regel in `dart_test.yaml` und `mobile.instructions.md`
- **WHEN** retro den Vorschlag prüft
- **THEN** findet `git grep -n -- --update-goldens origin/main -- . ':!openspec/changes/archive'` auch `apps/mobile/README.md`, und der Vorschlag gleicht es an.
