# Merge-Kriterien

Alle Belege gelten für dieselbe aktuelle PR-Head-SHA. Unmittelbar vor Merge Remote-Head erneut lesen und den Merge an diese SHA binden.

- Akzeptanzkriterien vollständig umgesetzt; OpenSpec im selben PR archiviert und Hauptspecs strikt validiert.
- Vollständiger Diff einschließlich generierter Dateien und finalem Spec-Sync geprüft. Keine abgeschnittene Review-Abdeckung.
- Alle relevanten CI-Checks und erforderlichen Checks erfolgreich abgeschlossen. Fehlgeschlagene, wartende oder unbekannte Zustände blockieren. Path-gefilterte Workflows können nach nachgewiesener Nichtbetroffenheit entfallen; fehlende erwartete Checks sind kein Erfolg. Skips/neutral nur zulassen, wenn die konkrete Job-Bedingung sie für diesen Diff erwartbar macht und kein erforderlicher Check umgangen wird.
- Alle verbindlichen Review-Befunde behoben oder mit belegter Begründung erledigt. Erforderliche menschliche Freigaben vorhanden, keine unaufgelöste Änderungsanforderung.
- Sonar für betroffene Backend-/App-Projekte: aktuelle Analyse abgeschlossen, Gate OK, offene Issues und Security-Hotspots gelesen und bewertet. Neue relevante Findings beheben; unbegründet keine Regeln deaktivieren, Befunde nicht pauschal als false-positive markieren. Hotspot-Review bei fehlender Befugnis abwarten. Bei reinem Skill-/Dokumentationsdiff Sonar-Nichtbetroffenheit anhand Workflow-Pfadfiltern belegen.
- Branch aktuell genug für die Repository-Regeln; keine Konflikte, GitHub meldet mergefähig und `mergeable_state=clean` (oder äquivalent eindeutig erfüllt). Unbekannte Mergefähigkeit abwarten. Kein Admin-Bypass.

Sonar-Quellen für dieses Repo (API vollständig paginieren):
`https://sonarcloud.io/api/qualitygates/project_status?projectKey=<key>&pullRequest=<n>`,
`/api/issues/search?componentKeys=<key>&pullRequest=<n>&resolved=false`,
`/api/hotspots/search?projectKey=<key>&pullRequest=<n>`.
Keys: `playskyhd_gainer_backend` und `playskyhd_gainer_app`; vor Nutzung in den aktuellen Workflows verifizieren. Veraltete PR-Analysen dürfen kein neues Head freigeben; zugehörigen Analyse-/Check-Commit nachweisen, fehlende Zuordnung ist unbekannt. Secrets niemals ausgeben.

Infrastrukturfehler nur nach Diagnose erneut ausführen (etwa belegter Simulator-Boot-Timeout). Wiederholte echte Fehler reparieren; nie durch wiederholte Re-Runs einen zufällig grünen Lauf suchen.
