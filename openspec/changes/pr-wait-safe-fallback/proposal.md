# Proposal

## Why

In #652 / PR #664 lief `scripts/pr_wait.py` korrekt im Hintergrund, aber ein Agent wartete zusätzlich mit `until ! pgrep -f "pr_wait.py 664"; do sleep 15; done`. Die Mustersuche fand die eigene Shell, deren Kommandozeile das Muster enthält, und die Schleife endete nie. In #638 / PR #673 trat dasselbe Selbsttreffer-Risiko bei einer PID-Ermittlung per `pgrep -f` für `tail --pid` auf. `watch-pull-request` erlaubt ohne T3 nur den Hintergrundlauf und sagt nicht, wie ein Lauf aktiv bleibt oder wartet, ohne eigene Prozess-Watcher zu bauen. Außerdem setzt `watch()` ohne `--since` den Startzeitpunkt jedes Aufrufs (`since = args.since or now`); Wiederholungen ohne festen Cursor verlieren Kommentare aus den Pausen (Issue #665).

## What Changes

- `.agents/skills/watch-pull-request/SKILL.md` (kanonischer Ort): Fallback ohne T3 mit festem UTC-Cursor, drei Wegen in fester Reihenfolge (ein Hintergrundlauf mit Warten über das zurückgegebene Handle; kurze begrenzte Vordergrundläufe mit `--timeout` in ganzen Minuten und `--interval` in Sekunden; sonst `--once` und wartende Übergabe), Exitcode-Behandlung und Verbot eigener Prozess-Watcher (`pgrep -f`, Shell-Schleifen, PID-Dateien). T3-Priorität bleibt.
- `.agents/skills/pr-delivery/SKILL.md` Schritt 7, `.agents/skills/deliver-issues/SKILL.md` (delegierter Lauf) und `.agents/skills/babysit-pr/SKILL.md` (Abschnitt „Everywhere else“): widersprechende Sätze knapp angleichen bzw. auf den Fallback in watch-pull-request verweisen; keine neuen Skill-Kanten.
- `tests/skills/test_pr_wait.py`: Offline-Test für den Cursor über zwei Warteabschnitte mit einem dazwischen geschriebenen Kommentar.
- Entscheidung: kein design.md; Textfix in Regeln plus Vertragstest. Verworfen: PID-Ausgabe oder PID-Datei in `pr_wait.py` (neue Infrastruktur, löst das Problem der eigenen Watcher nicht); `--timeout`-Einheit ändern (bestehender Vertrag, out of scope).
- Non-Goals: `scripts/pr_wait.py`, dessen Minuten-/Sekundenformat und der T3-Transport bleiben unverändert. #659 (Kommentarauswertung) ist keine Voraussetzung.
- Security: keine Auswirkungen. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum PR-Wartefallback ohne T3; die Anforderung zur T3-Registrierung delegierter Läufe verweist für das Warten auf diesen Fallback.

## Impact

- Betroffen: die vier genannten Skill-Texte und `tests/skills/test_pr_wait.py`. Keine Produktkomponenten, APIs oder Datenmodelle.
