---
name: set-issue-status
description: Setze und verifiziere GitHubs nativen Issue-Status passend zum belegten fachlichen Fortschritt, ohne fremde laufende Arbeit zu überschreiben.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/set-issue-status/scripts/set_issue_status.py"]
---

# Set Issue Status

Lies [Architektur](../architecture.md) und [Issue-Lifecycle](../issue-lifecycle.md). Eingabe: Repository/Issue, Zielstatus, fachlicher Beleg, Modus und gegebenenfalls Besitz-/Wiederaufnahmebeleg. Keine anderen Skills aufrufen oder Assignees verändern.

Issue samt Assignees/state/status und authentifizierten Login frisch lesen. Bei fremder Zuständigkeit, unklarem eigenen aktiven Lauf oder widersprüchlichem Remote-Stand blocked-owned liefern. Bei bereits passendem Status nur verifizieren. Kein Rückstufen gestarteter Arbeit durch Ideen/Refinement, kein Schließen oder Reopen ohne Auftrag und Erfüllungsbeleg. Done erst nach vollständiger Akzeptanz, nicht wegen eines einzelnen Kind-PRs.

Den Übergang nach der Besitz-/Fortschrittsprüfung mit `python3 .agents/skills/set-issue-status/scripts/set_issue_status.py --repo <owner/repo> --issue <n> --status "<Name>" [--dry-run]` ausführen; den Status Duplicate nur mit `--duplicate-of <n>` (Original im selben Repository). Das Skript löst die Status-ID per eindeutigem Namen mit Pagination auf, schreibt bei bereits passendem Status nicht, wertet GraphQL-errors als Fehler, liest danach unabhängig neu und gibt vorher/nachher als JSON aus. Exit 0 = gesetzt oder verifiziert, 2 = blockiert ohne Schreiben (fremder Assignee, auch bei bereits passendem Status; Wiederöffnen eines geschlossenen Issues, Rückstufung gestarteter Arbeit auf Backlog/Todo, Done bei offenem, nicht gemergtem schließend verknüpftem PR, Duplicate ohne `--duplicate-of` oder bei mit anderem Status geschlossenem Issue; ein bestehendes Duplikat wird nur verifiziert), 1 = Fehler, ungültige Eingabe (`--duplicate-of` gleich `--issue` oder bei anderem Ziel) oder nicht bestätigter Übergang. `--allow-reopen`, `--allow-downgrade` und `--allow-unmerged` nur mit ausdrücklichem Auftrag. Die fachliche Besitzprüfung (Lauf-ID, aktive PRs, In review) bleibt Aufgabe dieses Skills. Die folgenden Abfragen beschreiben, was das Skript tut, und dienen als Rückfallweg.

Verfügbare Werte über `GET /repos/<owner>/<repo>/planning-statuses` prüfen. Für GraphQL tatsächliche Node-IDs lesen; REST-Zahlen sind keine GraphQL-IDs:

```graphql
query($owner: String!, $repo: String!, $number: Int!, $after: String) {
  repository(owner: $owner, name: $repo) {
    issue(number: $number) {
      id state status { id name } duplicateOf { id }
      closedByPullRequestsReferences(first: 20, includeClosedPrs: true) {
        nodes { number state } pageInfo { hasNextPage }
      }
    }
    planningStatuses(first: 100, after: $after) {
      nodes { id name }
      pageInfo { hasNextPage endCursor }
    }
  }
}
```

Bei hasNextPage der planningStatuses weiter paginieren. Vor Done nicht schreiben, solange ein verknüpfter PR `OPEN` und keiner `MERGED` ist oder die PR-Liste ohne sichtbaren `MERGED` unvollständig ist (hasNextPage, wie im Skript ohne Weiterblättern), außer mit ausdrücklichem Auftrag. Namen eindeutig auflösen; niemals IDs fest eintragen oder Werte raten. Nach erneuter Besitz-/Fortschrittsprüfung verifizierte IDs als strukturierte Variablen an gh api graphql oder gleichwertiges Tool übergeben:

```graphql
mutation($issue: ID!, $status: ID!) {
  setIssueStatus(input: {issueId: $issue, statusId: $status}) { clientMutationId }
}
```

Für Duplicate statt `setIssueStatus` das offene Issue mit der Node-ID des Originals schließen (Node-ID über `issue(number:) { id }` im selben Repository lesen) und danach zusätzlich prüfen, dass `duplicateOf { id }` diese Node-ID trägt. Ein bereits als Duplicate geschlossenes Issue gilt nur mit vermerktem `duplicateOf` als bestätigt, bei gegebenem Original nur mit dessen Node-ID:

```graphql
mutation($issue: ID!, $original: ID!) {
  closeIssue(input: {issueId: $issue, stateReason: DUPLICATE, duplicateIssueId: $original}) { clientMutationId }
}
```

GraphQL-errors auch bei HTTP 200 als Fehler behandeln. Danach unabhängig neu lesen und Status sowie erwartetes open/closed prüfen. Done schließt, offene Statuswerte können wieder öffnen: geschlossene Issues niemals versehentlich als In progress markieren. In review braucht einen offenen Nicht-Draft-PR; vor Rückstufung sämtliche übrigen verknüpften PRs prüfen.

Fehlender Preview-Zugriff/Berechtigung oder unbestätigter Übergang ergibt blocked-status, kein stiller Ersatz. Liefere vorher/nachher, Status-ID, Fortschritts-/Besitzbeleg und Ergebnis. Aktuelle [GitHub-Dokumentation](https://docs.github.com/en/issues/tracking-your-work-with-issues/learning-about-issues/about-issue-statuses) bei Preview-Änderungen prüfen.
