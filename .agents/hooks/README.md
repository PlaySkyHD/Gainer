# Graphify vor Sessionstart

Claude (`.claude/settings.json`) und Codex (`.codex/hooks.json`) führen denselben
Helfer `graphify_session_start.py` synchron bei Sessionstart, Wiederaufnahme,
Clear, Kompaktierung und Fork aus. Die Sitzung erhält erst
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

Fehlt einem Worktree `graphify-out/cache/ast`, kopiert der Helfer vor dem
Extract diesen Ordner aus dem Hauptcheckout desselben Repositorys (Elternordner
von `git rev-parse --path-format=absolute --git-common-dir`), unter demselben
Lock. Der Cache ist an Dateiinhalt und relativen Pfad gebunden; der Extract
verarbeitet danach nur geänderte Dateien, statt den ganzen Code neu zu lesen.
Kopiert wird nur `cache/ast`, nie `graph.json`. Ohne Cache im Hauptcheckout
läuft der Extract kalt. Kopiert wird in `cache/ast.seeding` und erst nach
vollständiger Kopie umbenannt; Reste eines abgebrochenen Laufs entfernt der
nächste Start. Ein Kopierfehler steht im Log, die Kopie wird verworfen
und der Extract läuft ebenfalls kalt. Ein vorhandener Worktree-Cache bleibt
unberührt. Andere Worktrees dienen nicht als Quelle.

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

## Hinweis auf veralteten Checkout

Beide Clients führen in derselben SessionStart-Gruppe zusätzlich
`stale_checkout_notice.py` aus. Die Handler laufen unabhängig; keiner setzt die
Reihenfolge des anderen voraus. Der Helfer ermittelt die Git-Wurzel wie oben,
holt `refs/heads/main` von `origin` nach `refs/remotes/origin/main` (ohne Force,
ohne Tags, ohne Auto-Maintenance, höchstens 20 Sekunden, ohne Git-Anmeldeabfrage)
und zählt die Commits von origin/main, die HEAD fehlen. Alle Git-Aufrufe teilen
sich höchstens 50 Sekunden, damit der Hook vor dem Client-Timeout von 60
Sekunden immer eine Ausgabe liefert.

- Nichts fehlt (auch Feature-Branch mit main): keine Ausgabe.
- Rückstand: Kontext „N Commits hinter origin/main“ mit HEAD- und
  origin/main-SHA. Skills und Regeln aus diesem Arbeitsbaum sind dann nicht
  aktuell.
- Divergenz: Kontext mit fehlenden main-Commits und eigenen Commits; ein
  Fast-forward ist nicht möglich.
- Fetchfehler, Timeout, fehlendes Git oder origin/main, kein Repository oder
  ungültige Eingabe: sichtbare Warnung „Aktualität gegenüber origin/main nicht
  bestätigt“. Remote-URL und Git-Fehlerausgabe erscheinen nicht.

Der Helfer endet immer mit Exit 0 und ändert außer dem Remote-Tracking-Ref
nichts: kein Merge, Checkout, Reset oder Stash. Das Aktualisieren gehört dem
Batch-Vertrag (`.agents/skills/batch-delivery.md`, „Skillbasis vor dem
Preflight“). Codex verlangt auch für diesen Hook die einmalige Prüfung über
`/hooks`. Manueller Aufruf:

```bash
python3 .agents/hooks/stale_checkout_notice.py <<<'{"hook_event_name":"SessionStart"}'
```
