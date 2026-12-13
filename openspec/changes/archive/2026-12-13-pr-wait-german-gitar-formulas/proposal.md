# Proposal

## Why

`scripts/pr_wait.py` erkennt eine saubere Gitar-Freigabe nur an vier englischen Schlussformeln mit großem „N“. Gitar schreibt bei deutschen PRs die Zusammenfassung oft auf Deutsch („Keine offenen Befunde.“) oder setzt ein Präfix davor („Approved; no issues were found.“). Seit PR #852 meldete `pr_wait.py --once` deshalb elf verschiedene Freigaben als `action needed`; Agenten mussten sie jeweils von Hand einordnen und mit `--since` neu prüfen (Issue #854).

## What Changes

- `CLEAN_REVIEW` in `scripts/pr_wait.py` setzt die Schlussformel aus kombinierbaren Teilen zusammen: optionales Präfix („approved; “, „genehmigt; “, „der review ist genehmigt; “, „freigegeben; “), Kern („keine offenen X (gefunden)“, „es wurden keine (offenen) X festgestellt/gefunden“ mit X aus Befunde, Findings, Punkte, Probleme) und optionales Suffix („; die Änderung/der PR ist genehmigt/freigegeben“). Erlaubte Satzanfänge: N, K, E, G, A, D, F, jeweils groß.
- Einschränkungen („aber“/„but“), kleingeschriebene Satzanfänge nach einem Punkt, weiterer Text nach der Formel und fremde Präfixe bleiben `action needed`.
- Echte Gitar-Kommentare aus #852, #865, #866, #895 und #929 werden Fixtures; Tabellen- und Handlungstests decken alle elf beobachteten Formeln ab.
- Kein Breaking Change: alle bisher erkannten Formeln und alle bisherigen Handlungsfälle bleiben gleich.

Non-Goals: Verification-Block „Dependencies N/N checked“ (#891), Sonar je Projekt (#862), andere Bots, `review_reason` außerhalb des Regex, Verhalten von `--since`, Vollständigkeit über die beobachteten Formeln hinaus.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Deutsche und vorangestellte Gitar-Schlussformeln erkennen“; die bestehende Anforderung „Gitar-Freigabe an einer Muster-Schlussformel erkennen“ bleibt unverändert.

## Impact

- Code: `scripts/pr_wait.py` (nur `CLEAN_REVIEW` und sein Kommentar).
- Tests: `tests/skills/test_pr_wait.py`, neue Fixtures unter `tests/skills/fixtures/gitar/`.
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Werkzeug außerhalb der Produkt-Journey.
- Security: keine Auswirkung. Eine zu weite Erkennung könnte offene Befunde übersehen; die Handlungsfälle sichern das ab.
