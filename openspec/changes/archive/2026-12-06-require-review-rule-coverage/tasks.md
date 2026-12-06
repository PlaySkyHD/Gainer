# Tasks

## 1. Review-Vertrag

- [x] 1.1 Schritt 4 um einzeln benannte Pflichtregeln, Bestätigung je Pfad und Existenzprüfung optionaler Einstiegsdateien ergänzen; positive, fehlende, negative und pauschale Bestätigung gegen die Spec-Szenarien prüfen.
- [x] 1.2 Schritt 6 und Abschluss um unabhängige gezielte Nachprüfung des betroffenen ursprünglichen Diffs, vollständigen Kontext neuer Tasks und Head-Grenze ergänzen; Szenarien zu Nachlesen allein, gleichem/neuem Head und unlesbarer Pflichtdatei prüfen.

## 2. Zusammenhängender Abgleich

- [x] 2.1 Markdown-Links und Schritte 4–6 samt Abschluss auf Widerspruchsfreiheit prüfen; `python3 scripts/check_skill_layers.py`, bestehende Skill-Tests und strikte Change-Validierung ausführen und Design/Spec gegen Umsetzung abgleichen.

## Workflow follow-up

- Umsetzung samt aktivem Change committen, genau diesen Change mit Hauptspec-Sync archivieren, `openspec validate --specs --strict` ausführen und Archiv separat committen.
- Vollständigen archivierten Diff unabhängig durch Claude prüfen lassen; Regelpfad-Abdeckung ausdrücklich ausweisen. PR-CI/Issue linkage und Merge nach bestehendem Delivery-Vertrag.
