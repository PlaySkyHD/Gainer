---
name: watch-pull-request
description: Beobachte einen Pull Request bis zum nächsten relevanten Ereignis und liefere einen Wiederaufnahmepunkt. Nutze den T3-Watcher, wenn verfügbar.
metadata:
  layer: "1"
---

# Watch Pull Request

Lies [die Architektur](../architecture.md). Eingabe: PR-URL, aktueller Head-SHA, offener Schritt und Wiederaufnahmepunkt des Aufrufers.

Entdecke T3-Watch-Tools. Wenn `watch_pull_request` verfügbar ist, Watch registrieren, Status speichern und den Turn beenden. T3 weckt bei abgeschlossenen Checks, neuen Kommentaren oder Konflikten. Nach Wake-up zum gespeicherten Aufrufer zurückkehren; kein eigenes paralleles Polling. Bei zunächst fehlendem T3-Katalog eine begrenzte direkte Capability-Abfrage versuchen; im ACP-Fallback den unterstützten Transport verwenden.

Ohne T3-Watch darf `scripts/pr-wait.sh --timeout 110 <pr>` über tatsächlich unterstützte Hintergrundausführung laufen. Kein Hintergrundprozess, dessen Lebensdauer mit dem Toolcall endet. Gibt es diese Möglichkeit nicht, einmal Status erfassen und den wartenden Zustand ehrlich übergeben; keine Verfügbarkeit vortäuschen und keine Endlosschleife starten.

Watcher-Ereignisse sind keine Merge-Freigabe. Der Aufrufer liest danach den aktuellen Head, CI, Reviews und Sonar neu. Vor Handback, Abschluss oder endgültigem Abbruch `unwatch_pull_request` aufrufen, wenn verfügbar. Liefere `waiting`, Ereignis oder konkreten Tool-Blocker; niemals selbst mergen.
