# Design

## Context

Die Regel steht als ein Punkt in der Designphase von `refinement-readiness.md`, direkt nach der Nachstellung von Bug-Issues. Der Delivery-Preflight braucht keine eigene Regel: Fehlende Belege ergeben dort schon `blocked-needs-refinement`.

## Decisions

- **Messbare Grenze statt „grün“:** Laut #1207 scheiterten 7 von 35 Versuchen (20 %). Drei Läufe sind dann auch ohne jede Wirkung mit 0,8³ = 51 % alle grün.
- **Gleiche Image-Version für Kontroll- und Messläufe:** Sonst misst der Vergleich das Image.
- **Ausnahme für Änderungen, die erst auf `main` wirken:** Ohne sie wären solche Issues nie `ready`. Der bestehende Nachweis nach Merge passt.
- **Messbranch ist ein Beleg, keine Implementierung:** Dieselbe Datei sagt „Die Designphase implementiert nichts“.
- **Treffer in `actions/runner-images` ist nur ein Hinweis:** Die Ursache belegen die eigenen Läufe.

Verworfen: eigenes Messskript (jede Messung misst andere Schritte) und dieselbe Regel zusätzlich in `testing.instructions.md` oder `refine-issue` (doppelte Pflege).

## Risks / Trade-offs

- Messläufe kosten vor `ready` CI-Zeit. Sie ersetzen dafür einen PR samt Review, der sein Ziel verfehlt.
