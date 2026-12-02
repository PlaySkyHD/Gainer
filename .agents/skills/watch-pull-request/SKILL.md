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

Nach jedem Wake-up und bevor ein PR als bereit gilt, `python3 scripts/pr_wait.py <pr> --once` ausführen. Es meldet fehlgeschlagene Checks, das Sonar-Gate mit offenen Issues und Hotspots für genau den aktuellen Head, Konflikte, Rückstand zu main, Änderungswünsche und neue Kommentare. Exit 0: bereit oder gemergt; 1: Handlung nötig; 3: noch ausstehend, erneut watchen; 2: nicht lesbar. Kommentare zählen ab ihrer letzten Bearbeitung; ein Review-Bot-Platzhalter mit Lade-Spinner bleibt ausstehend. Gemeldete Kommentare lesen und erledigen oder begründet als unkritisch einstufen, dann mit dem im Bericht genannten `--since <Zeit>` erneut prüfen; Exit 0 dieses Aufrufs gilt als bereit. Später bearbeitete Kommentare meldet es wieder.

Ohne T3-Watch darf `python3 scripts/pr_wait.py <pr> --timeout 110` über tatsächlich unterstützte Hintergrundausführung laufen. Es endet beim ersten Handlungsbedarf oder wenn der PR bereit ist und gibt dann den vollständigen Bericht aus. Kein Hintergrundprozess, dessen Lebensdauer mit dem Toolcall endet. Gibt es diese Möglichkeit nicht, einmal Status erfassen und den wartenden Zustand ehrlich übergeben; keine Verfügbarkeit vortäuschen und keine Endlosschleife starten.

Watcher-Ereignisse sind keine Merge-Freigabe. Der Aufrufer liest danach den aktuellen Head, CI, Reviews und Sonar neu. Vor Handback, Abschluss oder endgültigem Abbruch `unwatch_pull_request` aufrufen, wenn verfügbar und der Lauf einen eigenen Thread besitzt. Liefere `waiting`, Ereignis oder konkreten Tool-Blocker; niemals selbst mergen.
