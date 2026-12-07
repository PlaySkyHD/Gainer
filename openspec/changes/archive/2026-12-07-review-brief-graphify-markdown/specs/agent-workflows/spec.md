## ADDED Requirements

### Requirement: Graph-Hinweis im Review-Brief
Der Abschnitt „Werkzeuge“ des von `review_brief.py` erzeugten Review-Briefs SHALL neben `graphify query` vor grep dieselbe Ausnahme wie `CLAUDE.md` nennen: Reine Markdown-Fragen (Instructions, Skills, Specs) sucht der Reviewer direkt mit `git grep` ohne `graphify query`.

#### Scenario: Brief nennt beide Wege
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief mit `review_brief.py --base <basis> --head <head> --level low` erzeugt
- **THEN** nennt der Abschnitt „Werkzeuge“ `graphify query` für Code und `git grep` für reine Markdown-Fragen
