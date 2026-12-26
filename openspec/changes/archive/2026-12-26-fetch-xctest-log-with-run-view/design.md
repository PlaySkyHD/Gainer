# Design

## Context

Siehe proposal.md. Nach Issue #1224 verhalten sich `gh` 2.98.0 und 2.107.0 gleich: `gh api` auf `/logs` endet an den Jobs 160402635704 und 160408182348 mit Exit 1 und 0 Bytes, `gh run view --job <id> --log` mit Exit 0 und dem vollständigen Log.

## Goals / Non-Goals

- Ziel: ein Abruf, der bei Logs mit Farbcodes funktioniert.
- Kein Ziel: Änderung der Auswertung, der Rerun-Grenze oder der Merge-Freigabe.

## Decisions

- **`gh run view --job <job-id> --log`:** liefert Farbcodes als Text `^[[…`; die Muster aus Schritt 5 treffen weiter. Der `release`-Skill nutzt den Befehl schon.
- **Erst nach Ende des ganzen Laufs:** Vorher lehnt `gh run view` den Logabruf ab. Der Rerun folgt ohnehin erst danach.
- **Verworfen, `gh api --allow-escape-sequences`:** Ältere `gh`-Versionen kennen das Flag nicht.
- **Verworfen, zusätzlich `--attempt <n>`:** unnötig, weil `gh` das Log dieses Jobs über die Job-ID holt.
- **Eigene ADDED-Anforderung:** Die bestehenden Anforderungen zum Job-Limit nennen das Log ohne Abrufbefehl und bleiben richtig.

## Risks / Trade-offs

- [Unbekannte Job-ID oder abgelaufenes Log] → Exit ungleich 0 oder leere Datei zählt weiter als nicht lesbares Log.
