## MODIFIED Requirements

### Requirement: Rolle des Reviewers im Review-Brief
`review_brief.py` SHALL in jeder Variante des Briefs direkt nach „Ziel“ einen Abschnitt „Rolle“ ausgeben: Der Empfänger ist der Reviewer dieser Runde, startet keine weiteren Reviewer, Subagents oder `delegate_task`, führt den Ablauf aus `code-review/SKILL.md` nicht aus, weil dieser den Aufrufer beschreibt, und ändert weder versionierte Dateien noch Einstellungen des Rechners oder seiner Werkzeuge. Schritt 4 in `code-review/SKILL.md` SHALL den Abschnitt nennen.

#### Scenario: Volle Runde nennt die Rolle
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief mit `review_brief.py --base <basis> --head <head> --level low` erzeugt
- **THEN** folgt auf den Abschnitt „Ziel“ der Abschnitt „Rolle“ mit dem Verbot, weitere Reviewer, Subagents oder `delegate_task` zu starten

#### Scenario: Nachprüfungen nennen die Rolle
- **GIVEN** ein vollständig geprüfter Vor-Head und eine Prior-Datei
- **WHEN** der Agent den Brief mit `--merge-of <vor-head>` oder `--fix-of <vor-head>` erzeugt, auch wenn das Skript auf die volle Runde zurückfällt
- **THEN** enthält der Brief denselben Abschnitt „Rolle“ direkt nach „Ziel“
