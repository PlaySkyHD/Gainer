# Tasks

## 1. Umsetzung

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Sonar-Teil des Punkts zum Fremdwerkzeug-Verhalten: „`<ref>` ist der Tag der Plugin-Version;“ durch den Satz mit `filename`, `10.38.0.16364` und `10.38 (build 16364)` ersetzen. Prüfung: ``git grep -n 'Tag der Plugin-Version aus `filename`' -- .agents/skills/refinement-readiness.md`` trifft den Punkt, derselbe Satz nennt `10.38.0.16364` und `10.38 (build 16364)`, „sonar-python hat nach 4.26.0.19456 keine öffentlichen Tags“ ist weiter vorhanden.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh`, `check_skill_layers` und `tools/openspec/openspec.sh validate sonar-tag-from-filename --strict` grün; Anforderungstext unverändert 491 Zeichen (`wc -m`), Delta mit drei Szenarien.
