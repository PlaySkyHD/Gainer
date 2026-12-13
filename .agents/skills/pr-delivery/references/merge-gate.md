# Merge-Kriterien

Alle Belege gelten für dieselbe aktuelle PR-Head-SHA. Unmittelbar vor Merge Remote-Head erneut lesen und den Merge an diese SHA binden.

- Echte manuelle Development-Verknüpfung zum passenden Issue vorhanden und Issue linkage am aktuellen Head erfolgreich. Nach Link-Änderungen den Check neu anstoßen und die Zuordnung vor Merge erneut lesen; ein älterer grüner Check allein beweist den aktuellen Link-Stand nicht. Nur die im Check belegte Dependabot-Ausnahme ist zulässig.

- Akzeptanzkriterien vollständig umgesetzt; OpenSpec im selben PR archiviert und Hauptspecs strikt validiert.
- Vollständiger Diff einschließlich generierter Dateien und finalem Spec-Sync geprüft. Keine abgeschnittene Review-Abdeckung; der im Review-Brief ausgewiesene Spec- oder Hunk-Umfang gilt als vollständig.
- Unabhängiges Claude-Review über code-review am aktuellen Head abgeschlossen; Provider/Modell, Task- beziehungsweise Subagent-ID, Head-SHA und vollständige Abdeckung (oder eine Merge-Nachprüfung nach code-review an diesem Head, die die vollständige Abdeckung des Vor-Heads übernimmt) dokumentiert. gainer-review allein erfüllt diese Bedingung nicht. Das Codex-Review nach code-review ist am aktuellen Head abgeschlossen und seine Befunde sind erledigt, oder seine Nichtverfügbarkeit ist belegt. Bei Motion-Änderungen zusätzlich review-animations am aktuellen Head abgeschlossen und dessen Befunde erledigt.
- Alle relevanten CI-Checks und erforderlichen Checks erfolgreich abgeschlossen. Fehlgeschlagene, wartende oder unbekannte Zustände blockieren. Path-gefilterte Workflows können nach nachgewiesener Nichtbetroffenheit entfallen; fehlende erwartete Checks sind kein Erfolg. Skips/neutral nur zulassen, wenn die konkrete Job-Bedingung sie für diesen Diff erwartbar macht und kein erforderlicher Check umgangen wird.
- Alle verbindlichen Review-Befunde behoben oder mit belegter Begründung erledigt. Erforderliche menschliche Freigaben vorhanden, keine unaufgelöste Änderungsanforderung.
- Sonar für betroffene Backend-/App-Projekte: aktuelle Analyse abgeschlossen, Gate OK, offene Issues und Security-Hotspots gelesen und bewertet. Neue relevante Findings beheben; unbegründet keine Regeln deaktivieren, Befunde nicht pauschal als false-positive markieren. Hotspot-Review bei fehlender Befugnis abwarten. Nichtbetroffenheit wie in read-sonar-issues belegen.
- Branch aktuell genug für die Repository-Regeln; keine Konflikte, GitHub meldet mergefähig und `mergeable_state=clean` (oder äquivalent eindeutig erfüllt). Unbekannte Mergefähigkeit abwarten. Kein Admin-Bypass.

Sonar-Quellen für dieses Repo (API vollständig paginieren):
`https://sonarcloud.io/api/qualitygates/project_status?projectKey=<key>&pullRequest=<n>`,
`/api/issues/search?componentKeys=<key>&pullRequest=<n>&resolved=false`,
`/api/hotspots/search?projectKey=<key>&pullRequest=<n>`.
Keys: `playskyhd_gainer_backend` und `playskyhd_gainer_app`; vor Nutzung in den aktuellen Workflows verifizieren. Veraltete PR-Analysen dürfen kein neues Head freigeben: Remote-PR-Head mit `headSha.result` von read-sonar-issues abgleichen; nur `verified` ist grün. Projekt/PR, `headSha.analysed` und `analysisDate` dokumentieren. Den Remote-Head prüft der Aufrufer vorher und am Ende; den Sonar-Check am Head meldet `scripts/pr_wait.py`. Fehlende Zuordnung ist unbekannt. Secrets niemals ausgeben.

Infrastrukturfehler nur nach Diagnose erneut ausführen (etwa die Simulator-Meldungen aus pr-delivery Schritt 5), höchstens einmal je Fehler. Scheitert derselbe Schritt im Rerun erneut, die Ursache mit Run-URL und Meldung melden statt weiter neu zu starten. Wiederholte echte Fehler reparieren; nie durch wiederholte Re-Runs einen zufällig grünen Lauf suchen.
