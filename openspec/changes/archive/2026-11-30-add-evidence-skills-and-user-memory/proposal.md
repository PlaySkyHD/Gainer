# Proposal

## Why

Verbundene Assistenten (Claude, ChatGPT) lesen Gainer über MCP, kennen bisher aber nur den Skill `fitness-data-principles`: welches Tool welche Frage beantwortet. Fachwissen zu Training, Ernährung, Supplements, Plan und Zielen bringen sie aus ihrem allgemeinen Training mit, ohne Quellen und mit Zahlen, die oft zu genau oder veraltet sind. Ein Evidenzbericht mit Recherche-Notizen (Stand 30.11.2026) liegt vor und soll in allgemeine, streng studienbasierte Skills für alle Gainer-Nutzer übergehen.

Damit Assistenten nicht bei jeder Frage Ausrüstung, Einschränkungen oder Trainingstage neu erfragen, brauchen sie ein Gedächtnis. Das Coach-Gedächtnis entfällt mit dem Coach und dient nicht als Grundlage.

Außerdem brachen am 30.11. `get_training_today`, `get_body_goals` und `get_overview` in claude.ai mit einem Ausgabeschema-Fehler ab: Das Schema verlangt jedes Feld, die Ergebnisse ließen leere Felder weg.

## What Changes

- Acht neue Skills neben `fitness-data-principles`: sechs Fach-Skills (`training-program-design`, `training-progression-recovery`, `nutrition-energy-macros`, `protein-quality-and-diets`, `supplement-evidence`, `salt-and-hydration`) und zwei Ablauf-Skills (`training-plan-builder`, `personal-goal`). Jeder Skill hat eine kurze Auslöser-Beschreibung und lagert Details mit Quellen in `references/` aus.
- Neues Modul Nutzergedächtnis (`IUserMemory`) mit Tabelle `tracking.user_memory_entries`, Tools `get_user_memory`, `save_user_memory` und `delete_user_memory`, im Datenexport (`userMemories`) und mit dem Konto gelöscht.
- `fitness-data-principles` und die Server-Anweisungen nutzen das Nutzergedächtnis statt der Coach-Notizen. Kalorien- und Makroziele darf ein Assistent auf Wunsch als gekennzeichneten Vorschlag nennen.
- Tool-Ergebnisse senden leere Felder als `null`.
- Testfälle für die Skills unter `tests/mcp-skill-evals/`.

## Capabilities

### Modified Capabilities

- `ai-connector`: neue Anforderungen zu Nutzergedächtnis (lesen, schreiben, Grenzen, Prüffälligkeit, Konto), Ausgabeschema, Fach-Skills, Belegen, Sicherheit, Trainingsplan, persönlichem Ziel und Ernährungsziel-Vorschlägen; geändert „Lesende Tools“ und „Skill mit Grundsätzen“.
- `account-access`: geändert „Export der eigenen Daten“ um `userMemories`.

## Impact

- Backend: neues Core-Modul `Gainer.Core.Memory`, Adapter in `Gainer.Infrastructure.Memory`, Migration `AddUserMemory`, Export, MCP-Tools, Serialisierung der Tool-Ergebnisse.
- Kein Sync-Protokoll-Wechsel, keine App-Änderung. Eine App-Ansicht für das Gedächtnis folgt bei Bedarf; bis dahin sind die Einträge über den Assistenten und den Datenexport sichtbar.
- Konflikte erwartet mit PR #437 (Coach entfernen) in `GainerMcpGuidance.cs`, `fitness-data-principles`, `AccountDataExport` und dem Exportvertrag.
