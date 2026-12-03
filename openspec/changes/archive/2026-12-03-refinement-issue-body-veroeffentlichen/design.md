## Context

Refinement-Schritt 7 verlangt Fremdänderungen zu erhalten und nach dem Schreiben zurückzulesen. `set_issue_status.py` zeigt das Muster: Transport über `scripts/github_api.py`, JSON-Bericht, Exit 0/1/2, Tests mit gepatchtem Transport.

## Goals / Non-Goals

**Goals:** deterministischer Body-Write mit Konfliktprüfung auf Inhalt und Rücklesen.
**Non-Goals:** Merge von Fremdänderungen, Titel-/Label-Änderungen.

## Decisions

- Konflikt über Body-Inhalt statt `updatedAt`: Status- und Label-Writes ändern `updatedAt` ohne Body-Änderung (#590).
- Vergleich nach `rstrip()`: so ist der Vergleich unabhängig davon, ob GitHub abschließende Zeilenumbrüche speichert (#596); kein Fremdverhalten muss dafür belegt werden.
- Reihenfolge: Ist der aktuelle Body bereits gleich dem Entwurf, `unchanged` mit Exit 0 ohne PATCH, auch wenn er vom Basis-Body abweicht (nichts zu schreiben). Sonst bei Abweichung vom Basis-Body `conflict` (Exit 2, Unified Diff Basis→aktuell auf stderr, kein PATCH). Sonst PATCH und Rücklesen: gleich → `updated` (0), ungleich → `mismatch` (1).
- `--dry-run` liest und prüft, sendet nichts und meldet `dry-run`, wenn ein Write nötig wäre.
- REST statt GraphQL, wie im Issue entworfen. `--repo` per Regex `owner/name` und `--issue` als positive Zahl validiert, bevor sie in den Endpunkt gehen. Body wird per stdin (`--input -`) gesendet.
- `--body-file` und `--base-body-file` müssen nach `os.path.realpath` im aktuellen Arbeitsverzeichnis oder im System-Temp-Verzeichnis (`tempfile.gettempdir()`) liegen; sonst Exit 1 ohne Lesen. Grund: Sonar `pythonsecurity:S8707`, ein Agent soll über das Skript keine beliebigen Dateien lesen und veröffentlichen.
- Dateien werden als UTF-8 gelesen; API-, Datei- und Validierungsfehler ergeben Exit 1 mit Meldung auf stderr.

## Risks / Trade-offs

- Zwischen Lesen und PATCH bleibt ein kurzes Rennfenster; das Rücklesen erkennt dann `mismatch` nicht, weil der eigene Body gewinnt. Akzeptiert: GitHub bietet keinen bedingten Issue-Write.
