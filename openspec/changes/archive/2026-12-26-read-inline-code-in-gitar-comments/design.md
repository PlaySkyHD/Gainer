# Design

## Context

Siehe proposal.md. Aufrufer von `parse_sections` sind `gitar_reason` und `spinner_reason`; beide sind betroffen. Das Refinement hat 368 Gitar-Kommentare ausgewertet: Bei keinem ändert sich das Ergebnis von `gitar_reason`.

## Goals / Non-Goals

- Ziel: Tags in Inline-Code als Text lesen, ohne ein echtes Tag, einen Badge oder einen Befundtitel zu verdecken.
- Kein Ziel: Markdown vollständig parsen.

## Decisions

- **Maskieren vor `HTMLParser`:** `&lt;` wird im Text wieder zu `<`; der Parser selbst bleibt unverändert.
- **Gleich lange Backtick-Läufe innerhalb einer Zeile:** wie CommonMark. Über Zeilen hinweg könnten einzelne Backticks echte Tags verdecken; solche Spans kamen nicht vor.
- **Zeile an den Backtick-Läufen zerlegen statt einer Regex mit Rückverweis:** Die Regex aus dem Issue hat superlineares Backtracking (Sonar S8786). Beide Fassungen lieferten bei 400.000 Zufallseingaben dasselbe Ergebnis.
- **Zeilen mit Tag oder HTML-Kommentar am Anfang bleiben unverändert:** Dort liest GitHub HTML, Backticks sind normaler Text.
- **Verworfen, ein Markdown-Parser als Abhängigkeit:** `pr_wait.py` nutzt nur die Standardbibliothek.

## Risks / Trade-offs

- [Unfertiges Tag in einem Codeblock oder mehrzeiligen Code-Span] → Der Kommentar bleibt `action needed`; ein unnötiges Lesen ist harmloser als ein falsches `ready`.
