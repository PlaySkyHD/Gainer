# Proposal

## Why

Gitar schreibt erledigte Befunde in seiner Code-Review-Zusammenfassung inzwischen als `<summary>Closed: <b>Quality:</b> …</summary>`. `all_closed` in `scripts/pr_wait.py` erkennt nur Summaries mit `✅` am Anfang. Darum meldete `pr_wait.py 1040 --once` die genehmigte Zusammenfassung mit „1 closed / 1 findings“ als Handlung, und jede neue Fassung weckte den Watch (#1045).

## What Changes

- `scripts/pr_wait.py`: Neben `CLOSED_MARK` eine Konstante für das Präfix `Closed: `; `all_closed` wertet einen verschachtelten Befund als erledigt, wenn seine Summary mit `✅` oder genau diesem Präfix beginnt.
- Neues Fixture `tests/skills/fixtures/gitar/approved_closed_prefix_pr1040.md` (Gitars öffentlicher Kommentar `issuecomment-7708001405`, Leerzeichen am Zeilenende entfernt) und Tests in `GitarCommentTests`.

Non-Goals: weitere Lockerungen (kein `closed:` klein, kein `Resolved:`), Wrapper-Zähler `✅ 1 closed` allein als Beleg, Änderungen an anderen Gitar-Abschnitten, an `watch-pull-request` oder an bestehenden Fixtures. Keine Breaking Changes: bisher erkannte Formate bleiben gleich. Security: Die Vertrauensgrenze bleibt unverändert, nur Kommentare von `gitar-bot[bot]` werden so gewertet und Text bleibt Daten; ein Befund ohne bekanntes Präfix bleibt Handlung. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent-Werkzeuge, nicht die Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass der PR-Watch Gitar-Befunde mit „Closed: “ als erledigt wertet.

## Impact

`scripts/pr_wait.py` (`all_closed`, neue Konstante), `tests/skills/test_pr_wait.py`, neues Fixture. Einziger Aufrufer von `all_closed` ist `review_reason`.
