# Proposal

## Why

`scripts/pr_wait.py` kennt im Gitar-Verification-Block nur Dependencies, die Gitar gar nicht geprüft hat (`0/<N> checked`, #693). In PR #885 meldete Gitar `Dependencies 7/7 checked` mit `No known advisories` und nur `No advisories`-Paketzeilen; bei grünen Checks und Sonar OK endete `pr_wait.py --once` trotzdem mit `action needed`. Der Agent musste den Kommentar von Hand einordnen und mit `--since` neu prüfen (Issue #891).

## What Changes

- `dependency_total` erkennt zusätzlich einen vollständig geprüften Block: Zähler `<N>/<N> checked`, danach genau das Badge `No known advisories`, nur Paketzeilen `✅ `<name>@<version>` <kbd>No advisories</kbd>` und höchstens `<M> more dependencies`. Eltern- und Kindzähler müssen als Paar (geprüft, gesamt) übereinstimmen.
- Teilprüfung, abweichende Gesamtzahlen, Advisory, gemischte Paketstatus, fehlendes oder vertauschtes Badge und Zusatztext bleiben `action needed`. Das Verhalten für `0/<N>`-Blöcke bleibt gleich.
- Der echte Kommentar aus PR #885 wird Fixture; Handlungstests decken die Abweichungen ab.
- Kein Breaking Change.

Non-Goals: Code-Review-Schlussformeln (`CLEAN_REVIEW`, #854), Sonar je Projekt (#862), NuGet-Advisory-Restores (#881), Dependencies mit Advisory als Info, andere Bots, Verhalten von `--since`.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Gitar-Verification mit vollständig geprüften Dependencies“; Szenario „Geprüfte oder unklare Dependencies“ der Anforderung „PR-Watch wertet bearbeitete Kommentare“ nimmt den geprüften Block aus.

## Impact

- Code: `scripts/pr_wait.py` (`DEPENDENCY_*`-Konstanten, `is_dependency_line`, `dependency_total`, eine Zeile und Docstring in `verification_reason`).
- Tests: `tests/skills/test_pr_wait.py`, Fixture `tests/skills/fixtures/gitar/approved_checked_dependencies_pr885.md`.
- Keine APIs, Datenmodelle oder Backend-Komponenten; Agent-Werkzeug außerhalb der Produkt-Journey.
- Security: keine Auswirkung. Zu weite Erkennung könnte eine Advisory übersehen; exakter Badge-Vergleich und Handlungstests sichern das ab.
