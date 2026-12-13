## ADDED Requirements

### Requirement: Frontmatter-Formen der Instructions im Review-Brief
`review_brief.py` SHALL den Frontmatter-Schlüssel `paths:` einer Instruction als Block-Liste und als YAML-Inline-Liste `paths: ["a", 'b']` gleich auswerten. Jeder andere nicht leere Wert von `paths:` SHALL das Skript mit Exit 1 und einer Meldung mit dem Dateinamen auf stderr beenden, ohne einen Brief auszugeben. Jede Instruction außer `code-review.instructions.md` SHALL unter `.claude/rules/<name>.md` einen relativen Symlink auf `../../.agents/instructions/<name>.instructions.md` haben.

#### Scenario: Inline-Liste wie Block-Liste
- **GIVEN** eine Instruction mit `paths: ["**/*.sh"]` und eine mit derselben Angabe als Block-Liste
- **WHEN** das Skript die Globs beider Instructions liest
- **THEN** liefern beide `["**/*.sh"]`, und keine wird für einen Diff ohne `*.sh`-Datei verlangt

#### Scenario: Ungültiger Wert
- **GIVEN** eine Instruction mit `paths: foo`
- **WHEN** der Agent `review_brief.py` aufruft
- **THEN** endet es mit Exit 1 und einer Meldung mit dem Dateinamen auf stderr, ohne einen Brief auszugeben

#### Scenario: Symlink je Instruction
- **GIVEN** die Instructions unter `.agents/instructions/`
- **WHEN** die Skill-Tests laufen
- **THEN** liefert jede Instruction eine nicht leere Globliste oder keine `paths:`-Angabe, und jede außer `code-review.instructions.md` hat ihren relativen Symlink unter `.claude/rules/`; fehlt einer, schlägt der Test fehl
