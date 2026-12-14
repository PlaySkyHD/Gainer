# Proposal

## Why

In PR #978 schlug `issue_linkage.py link` zweimal mit „Manual Development linkage was not verified“ fehl. Der Body enthielt `Closes #864`; `closingIssuesReferences(userLinkedOnly: true)` blieb leer, ohne Filter stand #864 in der Liste. Erst nach dem Ersetzen durch `Issue: #864` gelang die Verknüpfung. Die Meldung nannte die Ursache nicht, sie musste per GraphQL-Abfrage gesucht werden (#979). create-pull-request/SKILL.md hält dasselbe Verhalten schon als Live-Beobachtung fest.

## What Changes

- `QUERY` in `.agents/skills/create-pull-request/scripts/issue_linkage.py` erhält die Variable `$userLinkedOnly: Boolean!`. `manual_links` übergibt `true` wie bisher; die neue Hilfsfunktion `closing_links` übergibt `false`.
- Scheitert die Verifikation in `link()`, fragt die Funktion die ungefilterte Liste ab. Enthält sie das Issue, lautet der Fehler „Manual Development linkage was not verified: PR body closes #<n> by keyword; replace it with `Issue: #<n>` and run link again“. Sonst bleibt die bisherige Meldung. Exit-Code bleibt 1.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Ursache einer gescheiterten manuellen Issue-Verknüpfung“.

## Impact

- Betroffen: `issue_linkage.py` und `tests/skills/test_issue_linkage.py`. Kein Produktverhalten, keine APIs oder Datenmodelle, daher keine Zuordnung zur Kernjourney.
- Non-Goals: automatisches Umschreiben des PR-Bodys, `check()`, `issue-linkage.yml`, create-pull-request/SKILL.md. Verworfen: Body-Regex auf `Closes|Fixes|Resolves #n`; GitHubs eigene Liste ist maßgeblich und erfasst alle Keyword-Formen.
- Security: nur eine zusätzliche lesende GraphQL-Abfrage über denselben Transport; keine Tokens oder Payloads in Meldungen. Breaking Changes: keine.
