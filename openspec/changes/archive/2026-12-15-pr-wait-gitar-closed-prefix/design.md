# Design

## Context

`review_reason` akzeptiert eine Gitar-Code-Review-Zusammenfassung mit Zähler `<N> closed / <N> findings` nur, wenn `all_closed` für jeden verschachtelten Block zutrifft. Die echte Zusammenfassung aus PR #1040 hat die Wrapper-Summary `<kbd>✅ 1 closed</kbd>` und darin `Closed: <b>Quality:</b> …`; die innere Summary scheitert an der Prüfung auf `✅`.

## Goals / Non-Goals

Ziel: das beobachtete Format als erledigt erkennen, ohne unbekannte Formate zu Info zu machen. Kein Ziel: weitere Präfixe oder Schreibweisen.

## Decisions

- Neue Konstante `CLOSED_PREFIX = "Closed: "` neben `CLOSED_MARK`; `all_closed` prüft `startswith((CLOSED_MARK, CLOSED_PREFIX))` auf der getrimmten Summary. Groß-/Kleinschreibung und Leerzeichen exakt, damit nur das beobachtete Format passt.
- Verworfen: den Wrapper-Zähler `✅ 1 closed` als Beleg nehmen. Ein offener Befund unter einem fehlerhaften Wrapper bliebe sonst unbemerkt.
- Die Prüfung gilt weiter für alle verschachtelten Blöcke, die Zählerprüfung `0 < total == closed` bleibt.

## Risks / Trade-offs

Ändert Gitar das Format erneut, meldet der Watch wieder Handlung; das ist der sichere Fehlerfall.
