# Tasks

## 1. Umsetzung

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Designphase: den Satz ab „Legt das Design Wortlaut einer Spec-Anforderung fest …“ durch den im Refinement von #1072 festgelegten Satz ersetzen (vollständige Längenbedingung plus Szenario-Regel aus #1082, Link auf openspec-sync-specs, ohne Rückverweis auf implement-issue). Prüfung: `git grep -n 'omits scenario' -- .agents/skills/refinement-readiness.md` trifft den Satz, `git grep -n 'Regel: \[implement-issue\]' -- .agents/skills/refinement-readiness.md` trifft nichts.
- [x] 1.2 `.agents/skills/implement-issue/SKILL.md` Schritt 2: den Satz zur 500-Zeichen-Grenze durch den Verweis auf die Designphase von `refinement-readiness.md` ersetzen. Prüfung: `git grep -n "statt eine bestehende" -- .agents/skills/implement-issue/SKILL.md openspec/specs/agent-workflows/spec.md` trifft nach dem Archivieren nichts, `git grep -n "refinement-readiness" -- .agents/skills/implement-issue/SKILL.md` trifft Schritt 2.

## 2. Abschluss

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `tools/openspec/openspec.sh validate modified-length-and-scenarios --strict` grün; Anforderungstexte höchstens 500 Zeichen (`wc -m`: 343 und 380). Abweichung vom Refinement: Das Beispiel im neuen Szenario nennt den aktuellen Namen „Coverage-Gate und Subprozess-Regel für Agent-Skripte“, weil #1076 die im Refinement genannte Anforderung umbenannt hat.

## Workflow follow-up

- Archivieren mit `tools/openspec/openspec.sh archive modified-length-and-scenarios -y`, danach `tools/openspec/openspec.sh validate --specs --strict`.
