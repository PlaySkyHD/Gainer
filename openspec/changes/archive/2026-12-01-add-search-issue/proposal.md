## Why
Ideenaufnahme und Retro wiederholen GitHub-Suchabfragen für Duplikate. Pagination, API-Grenzen und mehrere Suchvarianten sollen einheitlich behandelt werden.

## What Changes
Ein read-only search-issue auf L1 mit Python-Helfer verwendet den gemeinsamen GitHub-CLI-Transport. create-idea und retro rufen ihn vor dem Schreiben auf. Kein Produktverhalten, kein Deployment, keine automatische Issue-Bearbeitung oder Löschung.

## Capabilities
### Modified Capabilities
- agent-workflows: Wiederverwendbare Issue-Suche und belegte Duplikatprüfung.
