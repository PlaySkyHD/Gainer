# Design

## Context

Ein geändertes `runs-on` wirkt schon auf einem Wegwerf-Branch, die Ausnahme „Wirkung erst auf `main`“ greift also nicht. Image und Version stehen im Job-Log (`Image:`, `Version:`). GitHub wechselt die Versionen meist wöchentlich. Belege stehen in #1246.

## Decisions

| Fall | Messläufe (mindestens drei) | Kontrolllauf |
| --- | --- | --- |
| Lösung ohne Image-Wechsel | mit der Änderung | ohne sie, gleiche Image-Version |
| Lösung stellt `runs-on` auf ein anderes Image | alle auf derselben Version des neuen Images | auf dem bisherigen Image |
| Image-Wechsel mit weiterer, dafür nicht nötiger Änderung | Wechsel wie Zeile 2, die weitere Änderung getrennt wie Zeile 1 | ebenso |
| Wirkung erst auf `main` | Nachweis nach Merge | ebenso |

- **Auslöser:** nur ein geändertes `runs-on`, nach dem `Image:` im Log ein anderes Image nennt. Eine neue Version desselben Images ist kein Wechsel durch die Lösung.
- **Keine bestimmte Version für den Kontrolllauf:** GitHub gibt sie vor. Stattdessen nennt das Issue Image und Version jedes Laufs.
- **Getrennte Messung weiterer Änderungen:** Ein Image-Wechsel darf die Messung einer anderen Änderung nicht ersetzen.
- **MODIFIED statt ADDED:** Eine zusätzliche Anforderung ließe den alten Text ohne Ausnahme stehen und widerspräche ihm. Der Text ist gestrafft und bleibt unter 500 Zeichen.
- **Verworfen:** auf den Kontrolllauf bei einem Wechsel verzichten; dann fehlt der Vergleich.

## Risks

- Wechselt GitHub während der Messung die Version des neuen Images, müssen Läufe wiederholt werden. Das gilt heute schon ohne Image-Wechsel.
