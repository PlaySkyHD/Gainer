# Tasks

## 1. Ausgabeschema

- [x] 1.1 Test: alle lesenden Tools ohne Pflichtargumente gegen ihr Ausgabeschema, Konto ohne Gewicht und Zieldatum (rot ohne Fix)
- [x] 1.2 Tool-Ergebnisse senden leere Felder als `null`; bestehende Tests auf `null` statt fehlender Felder umgestellt

## 2. Nutzergedächtnis

- [x] 2.1 Core-Modul `IUserMemory` mit Regeln, Kategorien und Fehlercodes
- [x] 2.2 Postgres-Adapter, Tabelle `tracking.user_memory_entries`, Migration `AddUserMemory`
- [x] 2.3 Datenexport mit `userMemories`, OpenAPI neu erzeugt
- [x] 2.4 MCP-Tools `get_user_memory`, `save_user_memory`, `delete_user_memory`
- [x] 2.5 Tests: Store (Normalisierung, Duplikate, Konflikt, Grenze, Prüffälligkeit, Isolation, Kontolöschung), Export, MCP-Ablauf mit zwei Nutzern

## 3. Skills

- [x] 3.1 `fitness-data-principles` und Server-Anweisungen auf das Nutzergedächtnis umgestellt
- [x] 3.2 Fach-Skills mit Referenzen: Training (2), Ernährung (4)
- [x] 3.3 Ablauf-Skills `training-plan-builder` und `personal-goal`
- [x] 3.4 Prüfung: DOIs gegen Bericht und Notizen, keine zurückgezogenen Studien als Beleg, Preprint-Zahlen gekennzeichnet, nur existierende Tools
- [x] 3.5 Connector-Test liest alle Skill-Dateien und prüft Referenzen und Tool-Namen
- [x] 3.6 Testfälle unter `tests/mcp-skill-evals/`, Läufe mit und ohne Skill, Auslösetest der Beschreibungen

## 4. Abschluss

- [x] 4.1 README und SECURITY.md ergänzt
- [x] 4.2 `openspec validate --specs --strict` nach dem Archivieren
