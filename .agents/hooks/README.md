# Graphify vor Sessionstart

Claude (`.claude/settings.json`) und Codex (`.codex/hooks.json`) führen denselben
Helfer `graphify_session_start.py` synchron bei Sessionstart, Wiederaufnahme,
Clear und Kompaktierung aus; Codex zusätzlich beim Fork. Die Sitzung erhält erst
nach dem Refresh dessen Ergebnis als Kontext.

Voraussetzungen: Python 3, Git und `graphify` aus dem Paket `graphifyy` im PATH
oder unter `~/.local/bin`. Codex braucht aktivierte Lifecycle-Hooks und einen
vertrauenswürdigen Projektkontext. Neue oder geänderte Hooks müssen einmalig in
Codex über `/hooks` geprüft und vertraut werden; die Konfiguration umgeht diese
Client-Vorgabe nicht. Hooks im selben Arbeitsverzeichnis werden serialisiert.

Der Helfer ermittelt die Git-Wurzel aus dem Session-Arbeitsverzeichnis, auch bei
Start in einem Unterverzeichnis. Jeder Worktree besitzt einen eigenen Graphen.
`graphify extract . --code-only --no-cluster --max-workers 2` legt einen fehlenden
Graphen an und aktualisiert bestehende Graphen mit dem AST-Cache. Es werden
keine Dokumente, Bilder oder LLM-Extraktionen verarbeitet. Der Helfer deaktiviert
Graphifys automatisches Überschreiben installierter Skills.

`graphify-out/` ist bereits in `.gitignore` ausgeschlossen. Graph, Cache, Lock
und Log bleiben lokal; der Helfer verweigert den Refresh, wenn `graph.json`
getrackt oder nicht ignoriert ist. Nach einem frischen Clone/Worktree erzeugt
der erste Sessionstart den Graphen erneut. Versioniert werden nur Helfer,
Client-Konfigurationen und Tests. Keine Git-Hooks oder Hintergrund-Watcher nötig.

Bei fehlender CLI, Timeout oder Fehler wird die Sitzung mit einer sichtbaren
Warnung fortgesetzt: Der Graph gilt dann ausdrücklich nicht als aktuell.
Extraktionsausgabe steht in `graphify-out/session-start.log`. Ein Build hat
höchstens 180 Sekunden, ebenso das Warten auf einen anderen Refresh; die
Clients erlauben dem gesamten Hook 400 Sekunden. Manueller Wiederholungsaufruf:

```bash
python3 .agents/hooks/graphify_session_start.py <<<'{"hook_event_name":"SessionStart"}'
```

Verträge: [Codex Hooks](https://learn.chatgpt.com/docs/hooks),
[Claude Hooks](https://code.claude.com/docs/en/hooks).
