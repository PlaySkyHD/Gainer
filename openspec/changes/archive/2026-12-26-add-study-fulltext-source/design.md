## Context

„Quellen und Versatzprüfung für Rechenregeln im Refinement“ regelt, dass eine Quelle nötig ist, aber nicht den Abruf. Messungen vom 26.12.2026 stehen in #1195: Europe PMC antwortete zeitweise mit HTTP 500 oder gar nicht, `efetch` in unter 1 s.

## Decisions

- **Eine Stelle:** Die Regel steht im Punkt „Rechenregeln …“, weil sie nur dort gebraucht wird. Verworfen: Punkt zu Fremdwerkzeugen (anderes Thema).
- **`efetch` vor Europe PMC:** offizielle Schnittstelle, schnell, ohne Schlüssel. Verworfen: nur Europe PMC, weil der Ausfall belegt ist.
- **Prüfmerkmal Exit 0 und `<body`:** Vom Verlag gesperrte Artikel (`PMC10829124`) liefern HTTP 200 mit `<article`, aber ohne `<body`. Verworfen: Prüfung auf `<article`.
- **Kein Skript:** Ein `curl`-Aufruf genügt.
- **Eigene Anforderung** statt Änderung der bestehenden, weil sie den Abruf und nicht die Quellenpflicht regelt.

## Risks

- Ändern NCBI oder Europe PMC ihre Schnittstelle, fehlt `<body`. Dann gilt der Volltext als nicht gelesen, und das Refinement wählt eine andere Quelle.
