# Design

## Kontext

Refinement und Begründung der Schwelle stehen im Issue #873 („Soll / Design“). #877 hat inzwischen die Merge-Nachprüfung mit Delta-Scope ergänzt; dieser Change bleibt dazu konsistent.

## Entscheidungen

- **Klassifizierung in eigener Funktion** `read_extent(path, deleted, line_counts)`: Reihenfolge gelöscht → Hauptspec → groß → kein Vermerk. Hält `scope_section` und `merge_section` unter der Komplexitätsgrenze.
- **Zeilenzahl über Blob-SHAs**: `blob_pairs(root, base, head)` (aus #877) liefert die neuen Blob-SHAs der geänderten Pfade. Diese SHAs gehen per stdin an `git cat-file --batch`; so gelangen weder Pfade noch Nutzereingaben in die argv, und Pfade mit Zeilenumbruch stören das Batch-Protokoll nicht. Gelöschte Pfade (Null-SHA) werden nicht gelesen; Nicht-Blobs (Submodule) erhalten keine Zahl. Ein Blob mit NUL-Byte gilt als binär. Zeilen = Anzahl `\n`, plus eine unvollständige letzte Zeile.
- **Vermerke als Abbildung Pfad → Text** werden einmal in `main` berechnet und an `build_brief` übergeben; Review-Scope und Delta-Scope nutzen dieselbe Abbildung.
- **Hauptspec unabhängig von der Größe**: ein Archiv ergänzt oder ersetzt nur Anforderungen; `openspec validate --specs --strict` deckt die Struktur ab.
- **Anforderungstext**: „Review-Brief per Skript“ liegt nahe der 500-Zeichen-Grenze; der neue Umfang kommt deshalb als eigene ADDED-Anforderung, die bestehende erhält nur einen kurzen Verweis.

## Risiken

- Schwelle 1.500 ist empirisch (#829); sie steht als Konstante an einer Stelle.
