---
name: set-issue-status
description: Setze und verifiziere GitHubs nativen Issue-Status passend zum belegten fachlichen Fortschritt, ohne fremde laufende Arbeit zu überschreiben.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

# Set Issue Status

Lies [Architektur](../architecture.md) und [Issue-Lifecycle](../issue-lifecycle.md). Eingabe: Repository/Issue, Zielstatus, fachlicher Beleg, Modus und gegebenenfalls Besitz-/Wiederaufnahmebeleg. Keine anderen Skills aufrufen oder Assignees verändern.

Issue samt Assignees/state/status und authentifizierten Login frisch lesen. Bei fremder Zuständigkeit, unklarem eigenen aktiven Lauf oder widersprüchlichem Remote-Stand blocked-owned liefern. Bei bereits passendem Status nur verifizieren. Kein Rückstufen gestarteter Arbeit durch Ideen/Refinement, kein Schließen oder Reopen ohne Auftrag und Erfüllungsbeleg. Done erst nach vollständiger Akzeptanz, nicht wegen eines einzelnen Kind-PRs.

Verfügbare Werte über `GET /repos/<owner>/<repo>/planning-statuses` prüfen. Für GraphQL tatsächliche Node-IDs lesen; REST-Zahlen sind keine GraphQL-IDs:

```graphql
query($owner: String!, $repo: String!, $number: Int!, $after: String) {
  repository(owner: $owner, name: $repo) {
    issue(number: $number) { id state status { id name } }
    planningStatuses(first: 100, after: $after) {
      nodes { id name }
      pageInfo { hasNextPage endCursor }
    }
  }
}
```

Bei hasNextPage weiter paginieren. Namen eindeutig auflösen; niemals IDs fest eintragen oder Werte raten. Nach erneuter Besitz-/Fortschrittsprüfung verifizierte IDs als strukturierte Variablen an gh api graphql oder gleichwertiges Tool übergeben:

```graphql
mutation($issue: ID!, $status: ID!) {
  setIssueStatus(input: {issueId: $issue, statusId: $status}) { clientMutationId }
}
```

GraphQL-errors auch bei HTTP 200 als Fehler behandeln. Danach unabhängig neu lesen und Status sowie erwartetes open/closed prüfen. Done schließt, offene Statuswerte können wieder öffnen: geschlossene Issues niemals versehentlich als In progress markieren. In review braucht einen offenen Nicht-Draft-PR; vor Rückstufung sämtliche übrigen verknüpften PRs prüfen.

Fehlender Preview-Zugriff/Berechtigung oder unbestätigter Übergang ergibt blocked-status, kein stiller Ersatz. Liefere vorher/nachher, Status-ID, Fortschritts-/Besitzbeleg und Ergebnis. Aktuelle [GitHub-Dokumentation](https://docs.github.com/en/issues/tracking-your-work-with-issues/learning-about-issues/about-issue-statuses) bei Preview-Änderungen prüfen.
