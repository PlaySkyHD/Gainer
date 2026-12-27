## 1. Regel

- [x] 1.1 Abruf und Prüfmerkmal im Punkt „Rechenregeln …“ von `.agents/skills/refinement-readiness.md` ergänzen (`git grep -c 'europepmc/webservices/rest' -- .agents/skills/refinement-readiness.md` ergibt `1`)
- [x] 1.2 `efetch`-Befehl ausführen: `PMC7001906` endet mit Exit 0 und `<body`, `PMC10829124` mit Exit 0 ohne `<body`

## 2. Prüfung

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `tools/openspec/openspec.sh validate add-study-fulltext-source --strict` bestehen
