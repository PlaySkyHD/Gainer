## Context
55 Skills und 8 Skript-Einstiegspunkte sind über direkte Metadaten erfasst. Der bestehende Prüfer erzeugt ein Manifest und JSON/Mermaid. Die neue Ansicht soll dieselbe Wahrheit verwenden und beim normalen Pflegeablauf aktuell bleiben.

## Goals / Non-Goals
L5 bis L1 visuell erkunden, direkte Aufrufe und Skripte nachvollziehen, vollständig offline und deterministisch. Kein Laufzeit-Trace, keine transitiven Kanten, keine Browser-API-Abfragen und keine Bot-Commits auf main.

## Decisions
- `scripts/skill_graph.html` ist die gepflegte Vorlage. `docs/skill-graph.html` ist generierter Output. `--write-registry` erzeugt Registry und HTML gemeinsam; Render-Fehler werden vor Writes erkannt. Normale CLI-Prüfung validiert beide; Vorlagen- und Metadatenänderungen lösen Drift aus.
- `--format html` exportiert dieselben Bytes. Sortierte JSON-Schlüssel, sortierter Aufrufgraph, kein Zeitstempel, kein Netzwerk. JSON wird inert eingebettet, HTML-/Script-Trennzeichen und Unicode-Zeilentrenner escaped. UI verwendet textContent statt Metadaten als HTML auszuführen.
- Responsive Layer-Bänder und SVG-Kanten, Fokus/Klick fixiert Details, Hover/Fokus zeigt direkte Skripte. Suche nach Skill/Skript, Escape/Reset, keine eigene Skript-Schicht. Auf kleinen Displays scrollt nur der Graph seitlich. Hell/Dunkel verwendet Theme-Variablen mit Offline-Fallbacks; reduzierte Bewegung wird beachtet.
- Bestehende günstige Skill-CI läuft für alle main-PRs/main-Pushes. Sie prüft den Snapshot und exportiert das HTML-Artefakt. Sonar prüft die gepflegte Vorlage; nur die generierte identische Kopie ist aus der Analyse ausgeschlossen.

## Risks / Trade-offs
Bei vielen Kanten helfen Hervorhebung und auswählbare Kanten; vollständige Beziehungen bleiben erhalten. HTML ist ein Snapshot und wird über denselben verpflichtenden Regenerationsschritt wie layers.json aktualisiert. Drift blockiert den PR statt veraltete Ansichten still zu akzeptieren. Keine automatische Änderung fremder Worktrees oder ungeprüfte Commit-Writes.
