# Entscheidungen
- GitHub Search Issues über explizites Repository und is:issue, mehrere Suchvarianten pro Aufruf, Status/Labels als eigene Filter. Keine Skill-Aufrufe aus dem L1-Helfer.
- Bestehendes scripts/github_api.py übernimmt CLI/JSON/Fehler/Timeout. Fachliche Suchlogik bleibt beim Suchskill; keine zweite Transportimplementierung.
- Pagination bis zum beauftragten Limit beziehungsweise GitHubs 1000-Treffer-Grenze. Vollständigkeit je Suchvariante ausweisen, unvollständige API-Antworten als Fehler behandeln und Treffer deduplizieren. Keine PR-/Fremdrepository-Ergebnisse ausgeben.
- Suche liefert Kandidaten, keinen semantischen Duplikatentscheid. Höhere Skills prüfen Ursache/Evidenz und lesen bei Bedarf Kommentare über read-issue.
- Freie Suchbegriffe dürfen die dedizierten Scope-/Status-/Label-Filter auch innerhalb von Klammern nicht überschreiben. Retro-Duplikatprüfung bezieht alle Labels ein und priorisiert agent-retro-Kandidaten. Kleine gezielte Suchbudgets und explizite Rate-Limit-Fehler verhindern blinde Vollsuchen oder leere Erfolgsbehauptungen.
- PR baut auf dem gemeinsamen API-Helfer aus dem Issue-linkage-PR auf; nur dieser zweite Change gehört in den Diff gegen den ersten Branch.
