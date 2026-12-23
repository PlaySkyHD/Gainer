---
name: watch-pull-request
description: Beobachte einen Pull Request bis zum nächsten relevanten Ereignis und liefere einen Wiederaufnahmepunkt. Nutze den T3-Watcher, wenn verfügbar.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: ["scripts/pr_wait.py"]
---

# Watch Pull Request

Lies [die Architektur](../architecture.md). Eingabe: PR-URL, aktueller Head-SHA, offener Schritt und Wiederaufnahmepunkt des Aufrufers.

Entdecke T3-Watch-Tools. Ein delegierter Lauf ohne eigenen T3-Thread registriert keinen Watch, sein Orchestrator besitzt den PR; er wartet wie unten ohne T3. Wenn `watch_pull_request` verfügbar ist, Watch registrieren, Status speichern und den Turn beenden. T3 weckt bei abgeschlossenen Checks, neuen Kommentaren oder Konflikten. Nach Wake-up zum gespeicherten Aufrufer zurückkehren; kein eigenes paralleles Polling. Bei zunächst fehlendem T3-Katalog eine begrenzte direkte Capability-Abfrage versuchen; im ACP-Fallback den unterstützten Transport verwenden.

Nach jedem Wake-up und bevor ein PR als bereit gilt, `python3 scripts/pr_wait.py <pr> --once` ausführen. Es meldet fehlgeschlagene Checks, das Sonar-Gate mit offenen Issues und Hotspots für genau den aktuellen Head, Konflikte, Rückstand zu main, Änderungswünsche und neue Kommentare. Exit 0: bereit oder gemergt; 1: Handlung nötig; 3: noch ausstehend, erneut watchen; 2: nicht lesbar. Kommentare zählen ab ihrer letzten Bearbeitung; ein Review-Bot-Platzhalter mit Lade-Spinner bleibt ausstehend, außer in Gitars Top-Level-Kommentar: Dort ist er unabhängig vom Zeitpunkt nur Info, über einem offenen Befund oder unbekannten Abschnitt aber Handlung. Steht er nach einem Fix-Push noch über dem alten Befund und ist dieser am neuen Head behoben oder begründet eingestuft, mit dem genannten `--since` erneut prüfen, nicht auf Gitar warten. Auch ein laufender Gitar-Check ist nur Info; ein fehlgeschlagener bleibt Handlung. Ein vollständig erkannter Gitar-Zusammenfassungskommentar ohne offenen Befund (CI-Analyse ohne fehlgeschlagenen Check, Approval ohne offene Findings) steht nur als Info im Bericht, ebenso ein Gitar-Kommentar, der nur den Free-Plan- oder Monatslimit-Hinweis enthält (Grund `…, no review`; das ist kein Review); alle anderen Kommentare bleiben Handlung. Gemeldete Kommentare lesen und erledigen oder begründet als unkritisch einstufen, dann mit dem im Bericht genannten `--since <Zeit>` erneut prüfen; Exit 0 dieses Aufrufs gilt als bereit. Später bearbeitete Kommentare meldet es wieder.

## Fallback ohne T3-Watch

Vor dem ersten Lauf die aktuelle UTC-Zeit als Cursor festhalten (`date -u +%Y-%m-%dT%H:%M:%SZ`) und jedem Aufruf als `--since <cursor>` übergeben; ohne `--since` zählt jeder Lauf erst ab seinem eigenen Start und verliert Kommentare aus den Pausen. Den Cursor nur auf den `--since`-Wert eines Berichts vorrücken, dessen gemeldete Kommentare erledigt oder begründet eingestuft sind. Eine spätere Startzeit, ein Timeout oder ein neuer Head ersetzt ihn nicht.

Den ersten passenden Weg wählen:

1. **Hintergrund:** Bei tatsächlich über Aufrufe hinweg unterstützter Hintergrundausführung, wenn der Lauf seinen Turn bis zur Benachrichtigung beenden darf, genau einen Lauf `python3 scripts/pr_wait.py <pr> --timeout 110 --since <cursor>` starten und über das Prozess- oder Session-Handle warten, das die Umgebung dafür zurückgibt. Kein Hintergrundprozess, dessen Lebensdauer mit dem Werkzeugaufruf endet.
2. **Aktiv im Vordergrund:** Muss der Lauf aktiv bleiben, kurze begrenzte Läufe `python3 scripts/pr_wait.py <pr> --timeout <ganze Minuten> --interval <Sekunden> --since <cursor>` ausführen. `--timeout` zählt ganze Minuten (mindestens 1), `--interval` Sekunden (mindestens 10). Pausen enden an der `--timeout`-Grenze, die letzte wird auf die Restzeit gekappt. Danach folgt höchstens ein abschließender Snapshotversuch; dessen GitHub-/Sonar-Laufzeit ist variabel, keine feste Sekundengarantie. Minuten plus diesen Abschlussversuch unter der Laufzeitgrenze eines Werkzeugaufrufs halten; ist diese Grenze unbekannt, `--timeout 1 --interval 30` verwenden.
3. **Sonst:** einmal `python3 scripts/pr_wait.py <pr> --once --since <cursor>` ausführen und den wartenden Zustand mit Cursor und Head als Wiederaufnahmepunkt übergeben; keine Verfügbarkeit vortäuschen.

Das Skript endet beim ersten Handlungsbedarf, bei bereitem PR oder beim Timeout und gibt den vollständigen Bericht aus. Exit 0: bereit oder gemergt. 1: gemeldete Handlung lesen und erledigen, dann gezielt weiter warten. 2: nicht lesbar, Grund und Wiederaufnahmepunkt melden. 3: Timeout, noch ausstehend; erneut über denselben Weg warten oder wartend übergeben, nie als bereit melden.

Keine eigenen Prozess-Watcher: keine PID per `pgrep -f` oder `ps`-Mustersuche, keine Shell-Schleife um `pr_wait.py`, keine PID-Dateien. Die Mustersuche trifft auch die eigene Shell, deren Kommandozeile das Muster enthält, und eine Warteschleife darauf endet nie (#665). Nur das Handle verwenden, das die Umgebung für den Lauf liefert.

## Abschluss


Watcher-Ereignisse sind keine Merge-Freigabe. Der Aufrufer liest danach den aktuellen Head, CI, Reviews und Sonar neu. Vor Handback, Abschluss oder endgültigem Abbruch `unwatch_pull_request` aufrufen, wenn verfügbar und der Lauf einen eigenen Thread besitzt. Liefere `waiting`, Ereignis oder konkreten Tool-Blocker; niemals selbst mergen.
