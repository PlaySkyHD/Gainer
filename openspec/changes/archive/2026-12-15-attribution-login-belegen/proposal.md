# Proposal

## Why

`leaving-pr-comments` verlangt in der Attribution „the user's name or GitHub login“, sagt aber nicht, woher der Login kommt. Im Lauf `retro-20261213a` übernahm ein Agent deshalb für sieben Kommentare den Namen aus älteren Kommentaren derselben Issues, obwohl `gh` mit einem anderen Login postete; alle sieben mussten korrigiert werden (#964). Im Repository arbeiten mehrere Personen, frühere Kommentare sind keine Quelle.

## What Changes

- `.agents/skills/leaving-pr-comments/SKILL.md`: Die Attribution nennt den Login, mit dem `gh` postet, belegt über `gh api user --jq .login`. Den Namen aus früheren Kommentaren zu übernehmen ist ausdrücklich verboten.
- Die Fußzeile der adaptierten Datei führt die Änderung („the verified login“) auf.
- Neue Anforderung in `agent-workflows`.

Non-Goals: Korrektur alter Kommentare, Änderungen an `reply_review_comment.py` (übernimmt den Body unverändert aus `--body-file`), Anzeigename statt Login.

Security: keine Auswirkung auf App, API oder Daten. Der Login wird nur zur Laufzeit abgefragt; Repo-Dateien enthalten keine echten Logins. Breaking Changes: keine.

Einordnung: Agent-Workflow, keine Produktfunktion; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Login der Kommentar-Attribution belegen“.

## Impact

`.agents/skills/leaving-pr-comments/SKILL.md`, `openspec/specs/agent-workflows/spec.md` (nach dem Archivieren).
