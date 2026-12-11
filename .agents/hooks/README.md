# Graphify vor Sessionstart

Claude (`.claude/settings.json`) und Codex (`.codex/hooks.json`) führen denselben
Helfer `graphify_session_start.py` bei Sessionstart, Wiederaufnahme, Clear,
Kompaktierung und Fork aus. Der Hook startet einen abgekoppelten Worker
(`--worker <run-id>`, eigene Session bzw. Prozessgruppe, ohne geerbte Ein- und
Ausgabe) und wartet höchstens `SYNC_BUDGET` = 45 Sekunden auf dessen Ergebnis.
Liegt es vor, erhält die Sitzung Erfolg oder Warnung als Kontext. Sonst kehrt der
Hook mit Exit 0 zurück und meldet in Kontext und Systemmeldung, dass der Aufbau im
Hintergrund weiterläuft und der Graph noch nicht als aktuell bestätigt ist.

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

`graphify-out/` ist bereits in `.gitignore` ausgeschlossen. Graph, Cache, Lock,
Log, Status und Laufkennung bleiben lokal; der Helfer verweigert den Refresh, wenn `graph.json`
getrackt oder nicht ignoriert ist. Nach einem frischen Clone/Worktree erzeugt
der erste Sessionstart den Graphen erneut. Versioniert werden nur Helfer,
Client-Konfigurationen und Tests. Keine Git-Hooks oder dauerhaften Watcher nötig.

Der Worker schreibt am Ende `graphify-out/session-start.status` (JSON mit
`run_id`, `state` `done` oder `failed`, Knoten und Kanten bzw. Fehler) atomar
über eine temporäre Datei, noch unter dem Lock. `graphify-out/session-start.run`
nennt den zuletzt gestarteten Lauf; nur der Hook schreibt ihn. Hat beim Erhalt
des Locks ein später gestarteter Lauf den Graphen bereits erfolgreich gebaut,
überspringt der Worker den Extract. Scheitert der Hook vor dem Start des Workers (etwa fehlende CLI),
schreibt er für seinen Lauf einen Fehlerstatus. Vor der
ersten Graph-Navigation nach einem Hintergrundhinweis wartet ein Agent mit

```bash
python3 .agents/hooks/graphify_session_start.py --wait
```

auf diesen Lauf, statt ein paralleles `graphify update .` zu starten. `--wait`
gibt eine Zeile aus und endet mit Exit 0 bei Erfolg, mit Exit 1 bei Fehler,
Timeout (360 Sekunden) oder einem Worker, der ohne Ergebnis endete (Lock frei,
Status passt nicht). Gleichzeitige Starts im selben Worktree warten am Lock;
jeder Hook wartet auf seine eigene `run_id` oder den Erfolg eines später
gestarteten Laufs.

Fehlt einem Worktree `graphify-out/cache/ast`, übernimmt der Worker vor dem
Extract unter demselben Lock den AST-Cache des Checkouts desselben Repositorys
mit dem jüngsten `graphify-out/graph.json`. Kandidaten sind der Hauptcheckout
(Elternordner von `git rev-parse --path-format=absolute --git-common-dir`) und
alle verknüpften Worktrees aus `<git-common-dir>/worktrees/*/gitdir`, ohne
`git`-Aufruf je Worktree; der aktuelle Worktree und nicht erreichbare Pfade
fallen weg. Der Cache ist an Dateiinhalt und relativen Pfad gebunden; der Extract
verarbeitet danach nur geänderte Dateien. Jede Datei wird per Hardlink in
`cache/ast.seeding` übernommen (graphify ersetzt Einträge per `os.replace` und
löscht sie per `unlink`, ändert also nie ein geteiltes Inode); scheitert ein Link,
wird die Datei kopiert, `*.tmp` wird übersprungen. Erst danach wird der Ordner in
`cache/ast` umbenannt; Reste eines abgebrochenen Laufs entfernt der nächste Start.
Übernommen wird nur `cache/ast`, nie `graph.json`. Ohne Quelle oder bei einem
sonstigen Fehler (Logzeile, Staging verworfen) läuft der Extract kalt. Ein
vorhandener Worktree-Cache bleibt unberührt.

Bei fehlender CLI, Timeout oder Fehler innerhalb des Budgets wird die Sitzung
mit einer sichtbaren Warnung fortgesetzt: Der Graph gilt dann ausdrücklich nicht
als aktuell. Extraktionsausgabe steht in `graphify-out/session-start.log`. Ein
Build hat im Worker höchstens 180 Sekunden, ebenso das Warten auf einen anderen
Refresh; die Clients erlauben dem gesamten Hook 400 Sekunden. Manueller
Wiederholungsaufruf:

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
