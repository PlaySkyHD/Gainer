# Design

## Context

Das Skript listet Dateien für Abhängigkeiten und Medien je einmal rekursiv ab der Wurzel und schließt nur feste Ordnernamen aus. Im CI-Job `lint` liegt kein Graph, deshalb fällt der Fehler nur lokal auf.

## Goals / Non-Goals

**Goals:** Ignorierte Dateien beeinflussen die Repository-Prüfung nicht; Verstöße in Repository-Dateien scheitern weiterhin.

**Non-Goals:** Suchmuster, Log-Aufruf-Prüfung, `-ArtifactPaths` und die Ausgabe mehrerer Verstöße ändern.

## Decisions

- **`git ls-files --cached --others --exclude-standard` als einzige Quelle beider Dateilisten.** Verworfen: `graphify-out` in die Ausschlusslisten aufnehmen; das nächste ignorierte Verzeichnis bräche die Prüfung wieder.
- **Git über `System.Diagnostics.Process` mit `-z` und UTF-8 lesen, Dateien über `System.IO.File` prüfen und lesen.** Verworfen: `& git` mit `Test-Path` und `Select-String`; PowerShell verändert dabei Pfade mit Wagenrücklauf oder Backslash, und die Prüfung übersähe diese Dateien.
- **Die Pfade streng aus den Rohbytes dekodieren:** U+FEFF am Anfang bleibt erhalten; bei ungültigem UTF-8 scheitert die Prüfung, statt die Datei zu übergehen.
- **Scheitert Git, scheitert die Prüfung.** Eine leere Liste darf nicht als bestanden gelten.
- **Im Arbeitsverzeichnis fehlende Dateien überspringen,** weil gelöschte Dateien bis zum Stagen im Index stehen. `git ls-files --deleted` nennt sie; der Vergleich läuft bytegenau vor der strengen Dekodierung, damit ein gelöschter Name mit ungültigem UTF-8 die Prüfung nicht abbricht.
- UI, lokale Persistenz, Sync, API, Fachdaten, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Windows wurde nicht erprobt] → UTF-8 ist ausdrücklich gesetzt, und Git liefert Pfade mit `/`, die PowerShell dort annimmt.
