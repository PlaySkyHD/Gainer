## Context

Graphify 0.9.126 unterstützt `extract --code-only --no-cluster` für lokale
AST-Extraktion und Cache-Wiederverwendung. Claude und Codex bieten synchrone
SessionStart-Hooks mit JSON-Eingabe einschließlich Session-Arbeitsverzeichnis.
Codex CLI 0.163.0 weist Lifecycle-Hooks als stabil und aktiviert aus.

## Goals / Non-Goals

Ziel: Graph im aktuellen Worktree vor Modellarbeit erstellen/aktualisieren und
Fehler ausdrücklich kenntlich machen. Keine versionierten Graphartefakte,
keine semantische Extraktion, keine API-Nutzung, keine Hintergrund-Watcher.
Keine automatische Toolinstallation oder Umgehung von Client-Hook-Vertrauen.

## Decisions

- Beide Client-Konfigurationen referenzieren denselben Python-Helfer in
  `.agents/hooks`. Der Einstiegspfad wird von der Git-Wurzel abgeleitet;
  der zu indexierende Worktree aus dem `cwd` des Hook-Events.
- `extract . --code-only --no-cluster --max-workers 2` läuft synchron;
  explizite Flags gelten für Erstaufbau und Folgeläufe. Graphify aktualisiert
  den AST-Cache. Skill-Autorefresh ist im Kindprozess deaktiviert.
- Vor dem Schreiben prüft Git, dass `graphify-out/graph.json` ignoriert und
  unversioniert ist. Die vorhandene `.gitignore` bleibt maßgeblich.
- Eine vom Betriebssystem freigegebene Dateisperre serialisiert Sessionstarts
  desselben Worktrees, ohne verwaiste Lock-Verzeichnisse. Andere Worktrees
  verwenden ihre eigenen Verzeichnisse.
- Build und Lock-Wartezeit sind jeweils auf 180 Sekunden begrenzt; die
  Client-Hooks erhalten insgesamt 400 Sekunden. Ausgabe landet im lokalen Log,
  nur das kurze Ergebnis wird als Session-Kontext geliefert.
- Fehlschläge liefern Warnung und Kontext „nicht als aktuell bestätigt“.
  Die Sitzung kann zur Fehlersuche fortgesetzt werden; der Hook behauptet
  dann keinen aktuellen Graphen. Kein verlässliches gemeinsames Blockieren
  durch beide Clients ist Teil dieses Vertrags.

## Risks / Trade-offs

- Ein erster Aufbau dauert länger als ein Cache-Refresh. Der synchrone Lauf
  vermeidet, dass erste Recherche und Aufbau gegeneinander laufen.
- Codex führt neue oder geänderte nicht verwaltete Hooks erst nach Vertrauen
  über `/hooks` aus. Projektvertrauen und verfügbare Toolchain sind Voraussetzungen.
- AST-Extraktion bildet nicht jede Sprachkonstruktion vollständig ab.
  Der Graph ergänzt das Lesen der Quellen.

## Validation

Konfigurierte Shell-Einstiege mit Pfaden mit Leerzeichen und Unterverzeichnissen;
Erstaufbau, Änderungen/Löschungen, nicht versionierte Artefakte, CLI-Fehler,
fehlende CLI, Timeout, konkurrierende Starts und getrennte Git-Worktrees.
Zusätzlich realer CLI-Aufbau und Refresh in einem temporären Git-Repository
sowie Hook-Ausführung am Gainer-Worktree. Keine Modellanfrage zum Test nötig.

## Open Questions

Keine. Clientseitige Vertrauensprüfung bleibt ausdrücklich beim Nutzer.

## Refinement-Übergabe

Der Readiness-Vertrag wird zur einzigen Quelle des standardmäßig agentischen
Übergabeziels. Die beiden Refinement-Skills verweisen darauf und halten den
Klärungsmodus getrennt fest. Eine interaktiv geklärte Idee erhält bei vollständiger
veröffentlichter Bereitschaft eine agentische Delivery-Empfehlung. Nur eine
ausdrückliche menschliche Hybrid-Vorgabe ändert das Ziel. Offene Fragen ergeben
weiterhin eine Blockade, keinen stillen Wechsel auf Hybrid. Das ändert nicht
den Default einer unabhängig gestarteten Delivery ohne Mode-Argument.
Eine Übergabevorgabe kann als „nur bis Hybrid refinen“ oder `--handoff hybrid`
erfolgen. Ein ausdrücklich gesetztes `--mode hybrid` betrifft dagegen nur die
Klärung und ändert ebenso wenig wie ein geerbter Modus das Übergabeziel.
