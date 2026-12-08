# Design

## Context

Siehe proposal.md. `read_runs` liest die Läufe am Head (`actions/runs?head_sha=`) und, falls ein Linkage-Lauf existiert, unfertige Dispatch-Läufe von `issue-linkage.yml`. `issue_linkage_line` behandelt nur den Fall „Lauf existiert, Check fehlt“. `sonar_lines` meldet „not expected“, sobald nichts pending ist.

## Decisions

- **Konstante statt YAML-Parsing:** `PULL_REQUEST_WORKFLOWS` nennt die vier Workflows. `pr_wait.py` liest kein YAML und hat den Stand des PR-Heads nicht lokal. Ein Offline-Test vergleicht die Konstante mit den `pull_request`-Triggern ohne `paths` in `.github/workflows/*.yml`; `dependabot-lockfiles.yml` ist ausdrücklich ausgenommen, weil seine Jobs nur für Dependabot laufen.
- **Nur PRs gegen `main`:** Die vier Workflows filtern auf `branches: [main]`. Ein gestapelter PR mit anderer Basis bekommt keine Läufe; Close/Reopen hilft dort nicht, deshalb erwartet `pr_wait.py` sie nur bei Basis `main` (Review-Befund).
- **Nur `event == "pull_request"` zählt:** Push-Läufe auf `main` oder Dispatch-Läufe belegen keinen PR-Lauf am Head.
- **Reihenfolge:** `missing_run_line` läuft in `check_lines` vor `issue_linkage_line` und damit vor `sonar_lines`; eine Zeile in `pending` unterdrückt „ready“ und „Sonar: not expected“ ohne weitere Änderung.
- **5-Minuten-Grenze nur ab PR-Erstellung:** Direkt nach dem Anlegen legt GitHub die Läufe mit Verzögerung an; dann lautet die Zeile „not created yet; wait“. Nach späteren Pushes legt GitHub die Läufe bei `synchronize` in der Regel binnen Sekunden an, deshalb gilt dort sofort die Reparatur. Das Alter misst `pr.created_at` gegen den Lesezeitpunkt des Snapshots; fehlt eines davon, gilt der PR als älter.
- **Reparatur:** Fehlt mindestens einer von `ci.yml`, `openspec.yml`, `skills.yml`, Close/Reopen (Linkage reagiert auf `reopened`). Fehlt nur `issue-linkage.yml`, der Dispatch-Befehl aus Schritt 4. Existiert der Check „Issue linkage“ bereits am Head (erfolgter Dispatch), entfällt die Zeile; läuft ein Dispatch noch, lautet sie „wait“.
- **Dispatches immer lesen:** `read_runs` liest unfertige Dispatch-Läufe jetzt auch ohne Linkage-Lauf am Head, damit ein laufender Dispatch nicht zu einem zweiten Dispatch-Hinweis führt. Kosten: zwei zusätzliche API-Aufrufe je Lesevorgang.

Verworfen: YAML zur Laufzeit lesen (keine Abhängigkeit, falscher Stand), automatisches Close/Reopen (das Skript bleibt lesend), Altersgrenze ab letztem Push (der Push-Zeitpunkt ist nicht zuverlässig lesbar).

## Risks / Trade-offs

- [Neuer Workflow mit `pull_request` ohne `paths`] → der Offline-Test schlägt fehl, bis die Konstante angepasst ist.
- [Unfertiger Dispatch eines anderen PR] → wie bisher nicht nach PR gefiltert; führt höchstens zu „wait“ statt Dispatch-Hinweis.
