## 1. Instruction ergänzen

- [x] 1.1 Sonar-Liste in `.agents/instructions/agent-config.instructions.md` direkt nach `python:S8786`/`python:S6019` um `python:S2190` und `python:S3516` ergänzen, ohne andere Punkte umzuordnen; Prüfung: `git diff` zeigt nur zwei hinzugefügte Zeilen in dieser Datei
- [x] 1.2 Vorbilder auf `main` belegen; Prüfung: `git grep -n 'def nested_blocks' origin/main -- scripts/pr_wait.py` und `git grep -n '^def main' origin/main -- .agents/hooks/stale_checkout_notice.py` liefern je einen Treffer
- [x] 1.3 Semantisches Regelreview der vier Fälle: rekursiver Kinderbaum ohne expliziten Abbruch → Arbeitsliste; Rekursion mit Basisbedingung → kein pauschales Verbot; reiner Hook mit behandeltem Warnpfad und Exit 0 → No-Return passend; CLI mit Exit 0/1/2 → Rückgaben und `sys.exit(main())` erhalten; Prüfung: Ergebnis im PR-Body festgehalten

## 2. Prüfung

- [x] 2.1 Skill-Konfiguration und Change bleiben gültig; Prüfung: `python3 scripts/check_skill_layers.py` und `openspec validate sonar-python-s2190-s3516-regeln --strict` grün
