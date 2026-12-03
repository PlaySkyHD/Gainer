## Context

Die Nachprüfung in `create-pull-request` vermeidet einen Dispatch, solange ein PR-Lauf existiert, weil beide Läufe die Concurrency-Gruppe `issue-linkage-<pr>` mit `cancel-in-progress` teilen (#483). Ein Lauf mit `startup_failure` hat aber nie einen Job gestartet und läuft nicht mehr; ein Dispatch bricht dann nichts ab.

## Decisions

- **Kanonische Regel in create-pull-request.** Dort steht die vollständige Reihenfolge. pr-delivery verweist für spätere Pushes auf diese Schritte, statt sie zu kopieren; create-pull-request ist dort bereits deklarierter Unterskill.
- **Kurze eigene Fassung in file-pr.** file-pr deklariert create-pull-request nicht als Unterskill und ist englisch; ein Markdown-Link wäre für `check_skill_layers.py` ein Skill-Aufruf. Deshalb steht dort die Regel in drei Sätzen mit Befehl.
- **Nach jedem Push wiederholen.** Der vom Dispatch veröffentlichte Check hängt am jeweiligen Head; ein neuer Push braucht einen neuen Nachweis.
- **Verworfen:** Body-Edit als Neustart. In PR #540 und #543 endete der dadurch ausgelöste Lauf erneut mit `startup_failure`.
