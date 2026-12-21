## Context

Siehe proposal.md, Abschnitt „Why“. Belege stehen in #1135: die OpenAPI-Beschreibung von GitHub zu `repos/create-release` und `repos/update-release` (Vergleich mit dem Default-Branch, kein Workflow-Recht für `GITHUB_TOKEN`, Antwort 404 oder 403) und die Läufe 50650580327 (v0.7.0, 403) und 48689006370 (v0.6.0, kein Workflow-Unterschied zu `main`, ok). `publish` liest nach dem Anlegen des Tags das Draft-Release per PATCH. Das ging bei v0.7.0 durch, weil `target_commitish` `main` ist und der Tag schon existierte.

## Goals / Non-Goals

Goals: Den Fall früh sichtbar machen, beim Publish eindeutig melden und ohne neues Secret auflösen.

Non-Goals: Den Tag automatisch in Actions anlegen (das bräuchte ein Token mit Workflow-Recht) und den Ablauf Deploy → Upload → Tag ändern.

## Decisions

- **Erkennung im Guard über HTTP-Status 403 oder 404 von `POST git/refs`.** `github_api.request` wirft `OSError` mit der `gh`-Meldung, die `(HTTP 403)` oder `(HTTP 404)` enthält. Die vorherigen GETs auf dasselbe Repository waren erfolgreich, also deutet 404 hier nicht auf ein fehlendes Repository. Andere Status bleiben bei der allgemeinen Meldung. Verworfen: die Ursache vorab per Compare-API prüfen. Der Default-Branch kann sich bis zum POST noch bewegen, und die Fehlerantwort ist der verlässliche Auslöser.
- **Fester Meldungstext als Konstante.** Der Skill erkennt den Fall an `GITHUB_TOKEN may not create the tag`. Die Konstante steht in `release_guard.py`.
- **Warnung in `validate` per `git diff --quiet`** gegen `origin/main`. Den Fetch dafür macht der Schritt „Require main…“ schon. Werte kommen über `env` (zizmor). Weil sich `main` bis `publish` noch ändern kann, bleibt es eine Warnung.
- **Weg ohne Secret:** Der Skill `release` legt den Tag mit dem lokalen `gh`-Token des Betreibers an (Scope `workflow`, Prüfung über `gh auth status`) und startet nur den Job `publish` mit `gh run rerun <run-id> --job <job-id>` neu. `publish` übernimmt einen vorhandenen Tag auf der SHA, das gibt es schon. Verworfen: GitHub App oder fine-grained PAT als Secret (Entscheidung des Nutzers vom 2026-12-21 in #1135).

## Risks / Trade-offs

- Ein 403 aus einem anderen Grund, etwa fehlendem `contents: write`, bekäme denselben Hinweis. Der Job setzt `contents: write` aber selbst, und die Meldung hängt den Originalfehler an.
- Der Skill braucht ein Betreiber-Token mit Scope `workflow`. Fehlt der Scope, hält er an und bittet um `gh auth refresh -s workflow`.
