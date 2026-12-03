## Why

Seit 2026-12-02 endet jeder `pull_request_target`-Lauf von `issue-linkage.yml` mit `startup_failure`: ohne Job und ohne Check-Run am Head (PRs #540, #542, #543, #549, #552). `create-pull-request` verlangt dann `gh run rerun`, das GitHub ablehnt („cannot be rerun; its workflow file may be broken“), und erlaubt den Dispatch nur ohne PR-Lauf für den Head. `file-pr` kennt ebenfalls nur „rerun unless success“. Agents mussten den funktionierenden Weg, den Dispatch nach jedem Push, jedes Mal selbst suchen (#541).

## What Changes

- `.agents/skills/create-pull-request/SKILL.md`, Nachprüfung nach der Verknüpfung: Schritt 3 leitet bei `startup_failure` oder abgelehntem Rerun zu Schritt 4. Schritt 4 erlaubt den Dispatch auch, wenn kein PR-Lauf des Heads einen Job gestartet hat. Neuer Absatz: Schritte 1 bis 4 nach jedem Push am neuen Head wiederholen.
- `.agents/skills/file-pr/SKILL.md`, Abschnitt „Submit“: dieselbe Regel kurz, mit Dispatch-Befehl und Wiederholung nach jedem Push.
- `.agents/skills/pr-delivery/SKILL.md`, Schritt 5: Die Prüfung am neuen Head schließt „Issue linkage“ nach create-pull-request ein.

Non-Goals: Die Ursache des `startup_failure` in `.github/workflows/issue-linkage.yml` bleibt außerhalb dieses Changes. Keine Skriptänderung, kein automatischer Dispatch.

## Capabilities

### Modified Capabilities
- agent-workflows: Endet der PR-Lauf von Issue linkage mit `startup_failure`, wird der Check per Dispatch angestoßen, nach jedem Push erneut.
