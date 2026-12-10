## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` 894fe468 am 2026-12-10:

- Die Bearbeitungshistorie von #804 zeigt für den 2026-12-09 „Protokoll 13“ in den Umsetzungsschritten 1, 3 und 8 und im Akzeptanzkriterium. Die heutige Fassung schreibt „auf die beim Merge nächste freie Nummer (heute 12; #817, #819 und #820 erhöhen sie ebenfalls)“. #819, #820 und #828 verwenden dieselbe Formel.
- `apps/mobile/lib/data/repositories/sync/sync_protocol.dart` Z. 21 enthält inzwischen `const nativeSyncProtocolVersion = 13;`. Ein Issue dieses Pakets ist also schon gemergt, und eine feste „13“ in #804 wäre jetzt falsch.
- `git grep -n -i 'freie Nummer' origin/main -- .agents` findet keine Regel. `sync.instructions.md` Z. 21 verlangt nur das Erhöhen beider Konstanten, `merge-pull-request/SKILL.md` Z. 23 die Deploy-Reihenfolge. Beides widerspricht der neuen Regel nicht.
- Die Hauptspec `agent-workflows` („Designphase und belegte Refinement-Bereitschaft“) nennt keine Zähler. `git grep -n -i 'Protokollversion' origin/main -- openspec/specs` trifft nur Produktspecs zum Verhalten des Protokolls, nicht dazu, wie es geplant wird.

## Goals / Non-Goals

Goals: Ein Refinement, das einen fortlaufenden Zähler erhöht, bleibt richtig, in welcher Reihenfolge parallele Issues auch gemergt werden.

Non-Goals: keine Regel in `pr-delivery` oder `merge-pull-request` und keine Prüfung des Zählers per Skript.

## Decisions

- **Ort: im Punkt „Gewählte Lösung …“, direkt nach „… Offline-/Sync- und Sicherheitsentscheidungen.“** Dort verlangt der Vertrag die Sync-Entscheidungen. Das Issue schlägt vor, den Satz ans Ende des Punktes zu stellen. Der Schlusssatz „Nicht betroffene Bereiche müssen kein künstliches Design erhalten.“ gilt aber für den ganzen Punkt und bleibt deshalb am Ende. Das Akzeptanzkriterium, dass Z. 21 die Regel enthält, ist so oder so erfüllt.
- **Wortlaut aus dem Issue, ohne den Satz „Grund: …“.** Die Begründung steckt schon im Begriff „beim Merge“. Ein Folgesatz hätte Z. 21 nur verlängert, und fünf weitere Issues des Batches ändern dieselbe Datei.
- **N ist der heutige Stand, nicht die nächste Nummer.** Ergänzung aus dem Review: #804 und #820 schreiben „heute 12“ für den Stand, #828 dagegen „N = nächste freie Nummer … aktuelle Version 12, also voraussichtlich 13“. Ohne Definition könnte ein Paket-Issue „(heute 13)“ und ein anderes „(heute 14)“ schreiben und dasselbe meinen. Der Satz nennt deshalb „mit dem Stand N auf `origin/main`“.
- **Beispiel statt abschließender Liste.** „wie `nativeSyncProtocolVersion`“ mit Pfad macht die Regel auffindbar. Andere fortlaufende Zähler, etwa Schemaversionen, fallen ebenfalls darunter, ohne dass jeder einzeln genannt wird. Die serverseitige Konstante `SyncProtocol.CurrentVersion` folgt laut `sync.instructions.md` derselben Nummer.
- **Keine Regel auf Implementierungsseite.** Die Vorgabe „beim Merge nächste freie Nummer“ steht danach im Issue selbst. Eine zweite Stelle in den Merge-Skills würde sie nur wiederholen.
- **Eigene Testdatei.** Folge-PRs ändern dieselbe Datei. Wie bei #849 hält ein eigener Test die Konflikte mit `test_refinement_readiness.py` klein.

## Risks / Trade-offs

- [Ein Refinement übersieht ein parallel erhöhendes Issue] → Die Nummer bleibt trotzdem richtig, weil sie erst beim Merge feststeht. Unvollständig ist dann nur der Hinweis auf den Konflikt. Die Dateinamensuche aus `refine-issue` findet solche Issues über `sync_protocol.dart`.
- [Der Pfad im Satz veraltet] → Der Test prüft, dass `sync_protocol.dart` existiert und `nativeSyncProtocolVersion` definiert.
