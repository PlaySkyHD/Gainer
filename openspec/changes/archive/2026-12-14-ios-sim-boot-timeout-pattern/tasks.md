# Tasks

## 1. Schrittgrenze

- [x] 1.1 `.github/workflows/mobile.yml`, Schritt „Boot iOS 17+ Simulator“: `timeout-minutes: 6` und Kommentar zum Puffer über dem Budget von 270 s; `python3 -m unittest tests/skills/test_ci_budget.py` grün. Beleg am Runner: Job „Mobile / iOS Simulator XCTest“ der PR-CI.

## 2. pr-delivery

- [x] 2.1 `.agents/skills/pr-delivery/SKILL.md` Schritt 5: Satz „Simulator-Fehler vor den XCTests sind Infrastruktur: …“ auf vier Muster je Schritt erweitern, Rerun-Regel und NU1901–NU1904-Satz unverändert.
- [x] 2.2 Akzeptanz-Grep über `SKILL.md` und den Spec-Delta findet beide neuen Muster mit Schritt; Skill-Prüfungen (`check_skill_layers`, Tests unter `tests/skills/`) grün.

## 3. Spec

- [x] 3.1 `openspec validate ios-sim-boot-timeout-pattern --strict` und nach dem Archiv `openspec validate --specs --strict` mit der gepinnten CLI grün.
