# Design

## Context

Drei Stellen regeln dieselbe Grenze: `implement-issue` Schritt 2 („unter 500“), `refinement-readiness.md` und die Anforderung „Spec-Länge in der Designphase“ („höchstens 500“). Maßgeblich ist der Validator der gepinnten CLI: Er warnt für ADDED und Hauptspecs bei `length > 500`, für MODIFIED nur bei `> 500` und zugleich länger als bisher.

## Goals / Non-Goals

Ziel: eine einheitliche Grenze „höchstens 500“, die dem Validator entspricht. Kein Ziel: weitere Längenregeln ändern.

## Decisions

- `implement-issue` an „höchstens 500“ angleichen. Verworfen: `refinement-readiness.md` an „unter 500“ angleichen; das wäre strenger als der Validator und hätte etwa die 500-Zeichen-Anforderung aus PR #1043 grundlos gekürzt.
- Die bestehende Anforderung per MODIFIED anpassen. Der neue Text hat 239 Zeichen (bisher 233) und bleibt weit unter der Grenze.

## Risks / Trade-offs

Senkt eine künftige OpenSpec-Version die Grenze oder ändert den Vergleich, müssen alle drei Stellen gemeinsam nachgezogen werden.
