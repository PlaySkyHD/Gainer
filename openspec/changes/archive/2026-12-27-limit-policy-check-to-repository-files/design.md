# Design

## Context

Das Skript listet Dateien für Abhängigkeiten und Medien je einmal rekursiv ab der Wurzel und schließt nur feste Ordnernamen aus. Im CI-Job `lint` liegt kein Graph, deshalb fällt der Fehler nur lokal auf.

## Goals / Non-Goals

**Goals:** Ignorierte Dateien beeinflussen die Repository-Prüfung nicht; Verstöße in Repository-Dateien scheitern weiterhin.

**Non-Goals:** Suchmuster, Log-Aufruf-Prüfung, `-ArtifactPaths` und die Ausgabe mehrerer Verstöße ändern.

## Decisions

- **`git ls-files --cached --others --exclude-standard` als einzige Quelle beider Dateilisten.** Verworfen: `graphify-out` in die Ausschlusslisten aufnehmen; das nächste ignorierte Verzeichnis bräche die Prüfung wieder.
- **Ausgabe mit `-z` und als UTF-8 lesen,** damit Pfade mit Umlauten oder Leerzeichen nicht maskiert oder verfälscht werden.
- **Scheitert Git, scheitert die Prüfung.** Eine leere Liste darf nicht als bestanden gelten.
- **Im Arbeitsverzeichnis fehlende Dateien überspringen,** weil gelöschte Dateien bis zum Stagen im Index stehen.
- UI, lokale Persistenz, Sync, API, Fachdaten, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Windows wurde nicht erprobt] → UTF-8 ist ausdrücklich gesetzt, und Git liefert Pfade mit `/`, die PowerShell dort annimmt.
