# Proposal

## Why

Seit 2026-12-02 endet der `pull_request_target`-Lauf von `issue-linkage.yml` regelmäßig mit `startup_failure` (Issue #580, PR #579). Am Head fehlt dann der Check „Issue linkage“, aber `scripts/pr_wait.py --once` meldet `ready`. Der Merge-Gate-Punkt „Issue linkage am aktuellen Head erfolgreich“ hängt so allein am Gedächtnis des Agenten.

## What Changes

- `scripts/pr_wait.py` liest die Workflow-Läufe des Heads mit Pfad und Ergebnis statt nur der Pfadmenge.
- Gibt es einen Lauf von `.github/workflows/issue-linkage.yml`, aber keinen Check „Issue linkage“ am Head, meldet das Skript `pending` mit der Reparatur nach `create-pull-request` (Schritte 2–4): unfertiger Lauf am Head oder unfertiger `workflow_dispatch`-Lauf des Workflows (läuft auf dem `main`-SHA) → warten, kein Dispatch (ein Dispatch bricht ihn über die Concurrency-Gruppe ab); gestarteter Lauf mit `failure`/`cancelled` → `gh run rerun <id> --repo <repo>` des jüngsten; nur wenn alle Läufe `startup_failure` haben → `gh workflow run issue-linkage.yml --repo <repo> --ref main -f pr_number=<n>` mit dem Zusatz `(pull_request_target run did not start)`.
- Offline-Tests in `tests/skills/test_pr_wait.py` decken alle drei Reparaturwege und den vorhandenen Check ab.

Non-Goals: Ursache des Startfehlers untersuchen oder beheben; automatisch dispatchen. Keine Security-Auswirkung (nur lesende GitHub-Aufrufe, die schon bestehen). Kein Breaking Change. Keine API, kein Datenmodell, kein Backend betroffen; Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass der PR-Wartehelfer einen fehlenden Check „Issue linkage“ trotz gestartetem Workflow-Lauf als ausstehend meldet.

## Impact

`scripts/pr_wait.py` (`fetch_snapshot`, `check_lines`, `Snapshot`), `tests/skills/test_pr_wait.py`. Alle Aufrufer von `pr_wait.py` (pr-delivery, watch-pull-request, babysit-pr, full-send, full-stop) erhalten die zusätzliche Pending-Zeile ohne eigene Änderung.
