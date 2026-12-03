## Context

Die Designphase in `refinement-readiness.md` listet, was das Refinement festhält. Für Bugs fordert sie eine Nachstellung; für das Soll nach dem Fix oder einem Feature fehlt eine Belegpflicht, wenn es vom Verhalten eines Fremdwerkzeugs abhängt.

## Decisions

- **Eigener Listenpunkt direkt nach der Bug-Nachstellung.** Der Punkt gilt für alle Issues; als Unterpunkt der Bug-Nachstellung wäre er auf Bugs beschränkt.
- **Eine Regelstelle.** `refine-issue` verweist bereits auf den Readiness-Vertrag; keine Kopie dort. Weil der Punkt zur Liste der festzuhaltenden Inhalte gehört, gilt ein fehlender Beleg wie jede andere materielle Lücke als `blocked-needs-refinement` im Delivery-Preflight.
- **Umgebungsneutral.** „Kurzer Lauf in einem Container“ statt eines Host-spezifischen Ablaufs; die Doku mit Version ist ein gleichwertiger Beleg, wenn kein Lauf möglich ist.
- **Verworfen:** Belegpflicht nur in der Delivery. Dann würde das Kriterium erst nach dem roten Lauf geändert, wie in PR #533.
