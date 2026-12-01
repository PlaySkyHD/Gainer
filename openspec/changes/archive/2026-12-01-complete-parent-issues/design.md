## Context
#411 hatte zwei, #407 drei vollständig erledigte Kinder mit gemergten PRs, blieb aber Backlog. Die Parents sind reine Übersichten. Ein Prozentwert allein reicht bei allgemeinen Parent-Issues nicht als Abnahme.

## Goals / Non-Goals
Erfüllte Übersichten zeitnah abschließen, ohne unerledigte Parent-Kriterien zu verdecken. Kein pauschales Auto-Close, Backlog-Scan, Reopen, neuer Implementierungsauftrag oder Release.

## Decisions
- L2 complete-parent-issue komponiert read-issue, link-issue-relations und set-issue-status auf L1. Die vorhandenen Adapter kapseln Datenzugriff und Writes; keine kopierte API-Befehlskette oder neuer Transport.
- Frische vollständig paginierte Beziehungen, Kommentare und Kind-Ergebnisse sind Pflicht. Not-planned/Duplicate bedeutet keine erfüllte Arbeit. Eigene Parent-Kriterien und offene verschachtelte Arbeit verhindern Abschluss.
- PR-Delivery prüft nach vollständigem Kind-Abschluss. Bei Wiederaufnahme prüfen die bereits-erledigt-Wege ebenfalls den Parent. Der zuständige höhere Aufrufer verarbeitet höchstens zehn deduplizierte Vorfahren und stoppt bei unerfülltem Scope oder Blocker. Kein L2-Selbstaufruf.
- Schreibauftrag und Besitzprüfung bleiben erforderlich. Abschluss wird als Done/closed/completed zurückgelesen; ein Parent-Blocker macht einen Kind-Merge nicht rückgängig.
- Neue fachliche Abschluss-IDs werden für die bestehende Retro vorgemerkt. Wiederholte Hilfsprüfungen erhalten keine doppelte Retro.

## Risks / Trade-offs
Die fachliche Kriterienbewertung bleibt Agent-Aufgabe. Eine GitHub Action kann einen vollständigen Scope nicht aus geschlossenen Kindern ableiten. Unvollständige oder widersprüchliche Daten blockieren; bereits geschlossene Parents werden nicht geöffnet.
