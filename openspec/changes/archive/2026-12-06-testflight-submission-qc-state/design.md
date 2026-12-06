# Design

## Context

`Client.call` in `scripts/testflight_whats_new.py` gibt bei einem Status aus `accept` `(status, json)` zurück und wirft sonst `TestFlightError` mit `api_errors`. `submit_for_review` akzeptiert heute 201 und 409.

## Goals / Non-Goals

**Goals:** Ein bereits eingereichter Build führt bei 409 und bei 422 `INVALID_QC_STATE` zu „already submitted“.

**Non-Goals:** Änderungen an `Client.call`, Vorab-GET, andere Status.

## Decisions

- `accept=(201, 409, 422)`; bei 422 die `errors[].code` des zurückgegebenen JSON prüfen. Endet keiner auf `INVALID_QC_STATE`, sofort `TestFlightError` mit Status und Codes. So bleiben echte Validierungsfehler sichtbar.
- Die Fehlermeldung ohne Einreichung nennt den tatsächlichen Status statt fest „HTTP 409“.
- Verworfen: 422 pauschal akzeptieren (verdeckt Fehler); vorab per GET prüfen (zusätzlicher Aufruf je Lauf, Race bleibt).

## Risks / Trade-offs

Apple kann den Code-Namen ändern; dann schlägt der Lauf wie bisher mit klarer Meldung fehl, statt still Erfolg zu melden.
