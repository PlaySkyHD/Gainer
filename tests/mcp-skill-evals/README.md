# Tests der MCP-Skills

Testfälle für die Skills unter `src/Gainer.Api/Mcp/Skills/`, im Format von `claude plugin eval` (Skill-Creator). Sie liegen bewusst nicht im Skill-Ordner: `WithSkillsFromSubdirectories` liefert jede Datei eines Skill-Ordners als Ressource an verbundene Assistenten aus, Testfälle gehören nicht dazu.

Aufbau je Fall: `<skill>/evals/<fall>/prompt.md` (Nutzernachricht), `case.yaml` (erwartetes Ergebnis), `graders/` (eine prüfbare Aussage je Datei) und bei Bedarf `files/tool-results.json` mit erfundenen Tool-Ergebnissen. Die Daten sind Beispiele, keine echten Fitnessdaten. Hat ein Fall `files/`, endet `prompt.md` mit `Input files: <Dateien>`, also den Pfaden relativ zu `files/`, durch `, ` getrennt. `case.yaml` setzt dann unter `context:` `scaffold_script: place-files.sh`, und das ausführbare `place-files.sh` im Ordner des Falls kopiert `files/` ins Arbeitsverzeichnis. Fälle ohne `files/` haben keine `Input files:`-Zeile und kein `scaffold_script`. `tests/skills/test_mcp_skill_evals.py` prüft das.

Die Läufe simulieren einen MCP-Client: Er bekommt die Server-Anweisungen aus `GainerMcpGuidance.Instructions`, liest die Skills nach ihren Beschreibungen und nimmt Tool-Ergebnisse aus `tool-results.json`. Verglichen wird mit einem Lauf ohne Skills.

Ergebnis der ersten Runde (30.11.2026, je ein Lauf, Claude Sonnet): mit Skills 97 % der Prüfaussagen erfüllt, ohne Skills 86 %. Den größten Unterschied gab es bei Ziel (Spanne statt Datum), Plan-Interview (Gedächtnis statt Rückfragen) und Supplements. In vier Fällen erfüllte auch der Lauf ohne Skills alle Aussagen; diese Aussagen trennen noch nicht scharf und sollten verschärft werden.

Ausführen mit der CLI (echte, kostenpflichtige Modellläufe), aus dem jeweiligen Ordner `tests/mcp-skill-evals/<skill>`: `claude plugin eval . --scaffold`. Die Skills selbst müssen dafür als Plugin-Skill verfügbar sein; ohne CLI laufen die Fälle wie oben beschrieben über Subagents.
