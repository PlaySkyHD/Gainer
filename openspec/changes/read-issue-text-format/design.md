# Design

## Context

`read_issue.py` (L1-Skript von read-issue) liest ein Issue per `gh api` samt allen Kommentarseiten und gibt `json.dumps(..., ensure_ascii=False, indent=2)` aus. `create-issue` und `batch-delivery.md` sowie die Spec-Anforderungen zu `status` und `createdAt` setzen das JSON-Objekt voraus.

## Goals / Non-Goals

**Goals:**
- Lesbare Textausgabe ohne JSON-Escapes, auch für mehrere Issues in einem Aufruf.
- Einzel-JSON bleibt bis auf `createdAt` je Kommentar unverändert.

**Non-Goals:**
- Text als Standard, JSON Lines, Kürzen von Bodies.

## Decisions

- `issue` mit `nargs="+"`; `read_issue` bleibt pro Issue unverändert aufrufbar. Mehrere Issues werden nacheinander vollständig gelesen, erst danach wird ausgegeben. So bleibt stdout bei einem Fehler leer, und Aufrufer sehen nie eine halbe Liste.
- Kopfzeile: `#<n> <title> | state=<state> | status=<name|null> | assignees=<a,b|-> | labels=<a,b|-> | created=<createdAt> | updated=<updatedAt>`, dann URL, Leerzeile, Body; je Kommentar `--- Kommentar <author> <createdAt> <url>` und Body. Trenner zwischen Issues: Zeile `====`.
- Fehlermeldung nennt die Eingabe (`Issue read failed: <eingabe>: <fehler>`), damit bei mehreren Issues erkennbar ist, welches scheiterte.
- Verworfen: Text als Standard (bricht `create-issue` und Spec), JSON Lines (Aufrufer erwarten ein Dokument).

## Risks / Trade-offs

- Mehrere Issues als JSON sind eine Liste statt eines Objekts; nur neue Aufrufe mit mehreren Nummern sind betroffen.
- Ein Issue-Body kann selbst `====` enthalten; der Trenner ist eine Lesehilfe, kein Parse-Format. Für Maschinen bleibt `json`.
