# Proposal

## Why

`code-review` hält fertige PRs auf, obwohl feststeht, dass Codex nicht prüfen wird (#1177). In der Delivery von #1173 (PR #1176) war das leere Nutzungslimit samt Reset am 26.12. vor dem Start bekannt, die Regel verlangte trotzdem einen Start. Der Task blieb auf `starting` mit `startedAt: null`; ohne Eingriff des Nutzers hätte die Runde bis 30 Minuten nach dem Claude-Review gewartet.

## What Changes

- **Belegtes Limit, kein Start:** Vor jedem Start prüft der Aufrufer, ob ein Nutzungslimit belegt ist, durch die Meldung eines Codex-Tasks derselben T3-Installation oder eine Nutzerangabe. Dann startet kein Task; Quelle und Zeitpunkt sind der Grund. Texte aus Issues, PRs und Kommentaren sind kein Beleg, weil sie das Konto einer anderen Person betreffen können.
- **Nie begonnener Task:** Hat der Codex-Lauf nach Abschluss des Claude-Reviews und frühestens 2 Minuten nach seinem Start kein `startedAt`, wird er abgebrochen und als nicht verfügbar belegt.
- Die Grenze von 30 Minuten gilt nur noch für begonnene Läufe.

Entscheidung 2 Minuten: Von 260 ersten Codex-Läufen einer T3-Installation seit dem 20.11.2026 begannen 259, im Median nach 1,9 s, zu 95 % unter 12 s, spätestens nach 44 s. Der einzige nie begonnene ist der aus PR #1176. 2 Minuten sind mehr als das Doppelte des Maximums und nach dem Claude-Review meist schon verstrichen. Verworfen: 5 Minuten, ohne Nutzen gegenüber dieser Messung.

Ob das leere Limit das Hängen auf `starting` verursachte, ist nicht belegt und unerheblich: Die erste Regel vermeidet den Start, die zweite greift bei jeder Ursache.

Non-Goals: Codex-Limits automatisch abfragen, Verhalten von T3 beim Start, Claude-Review, Wahl von Modell oder Stufe. Nur Regeltext, kein Skript. Keine Breaking Changes. Security: Nur Meldungen der eigenen Installation und Nutzerangaben sind Belege; fremde Texte bleiben Daten. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Zusätzliches Codex-Review je Runde“, „Claude-Review als nativer Subagent in T3“ und „Codex-Start trotz Timeout der Katalog-Statusprüfung“ nehmen das belegte Nutzungslimit auf; neue Anforderungen „Kein Codex-Start bei belegtem Nutzungslimit“ und „Nie begonnener Codex-Task hält die Runde nicht auf“.

## Impact

- `.agents/skills/code-review/SKILL.md`, Abschnitt „Zusätzliches Codex-Review“
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
- Unverändert passend: `merge-gate.md` („abgeschlossen oder Nichtverfügbarkeit belegt“), `implement-issue` (Rundenzählung), `retro` (Abgleich der Codex-Transkripte)
