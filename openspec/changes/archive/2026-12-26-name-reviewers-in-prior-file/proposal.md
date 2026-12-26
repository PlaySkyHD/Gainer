## Why

Der Brief einer Merge- oder Fix-Nachprüfung verweist für die Task- oder Subagent-ID der Vorrunde auf die Prior-Datei (#1200). `code-review` Schritt 6 verlangt dort aber nur Befunde und Antworten, und `review_brief.py` prüft den Inhalt nicht. Reviewer meldeten die ID deshalb als Lücke.

## What Changes

- Jede Review-Runde, auch Runde 1, hat in der Prior-Datei einen Abschnitt `## Runde <n> (<head>)`, der mit `Reviewer: <Provider>, <Modell>, <Task- oder Subagent-ID>` beginnt.
- `review_brief.py` endet bei `--fix-of` und `--merge-of` mit Exit 1, wenn der Abschnitt des Vor-Heads oder seine Reviewer-Zeile fehlt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Abschnitt je Runde ab Runde 1, Reviewer-Zeile und Abbruch des Skripts.

## Non-Goals

Prüfung, ob der Vor-Head wirklich vollständig geprüft wurde; Echtheit der IDs; Rundenzählung (#1211); Lesen in Teilen (#1206).

## Impact

- `.agents/skills/code-review/SKILL.md`, `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`.
- Bestehende Prior-Dateien ohne Abschnitt lehnt das Skript bei einer Nachprüfung ab; der Aufrufer ergänzt Überschrift und Reviewer-Zeile.
- Keine Änderung an APIs, Datenmodellen, Backend oder App und keine Auswirkung auf Nutzerdaten oder Sicherheit.
