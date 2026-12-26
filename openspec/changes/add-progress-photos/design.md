## Context

Gainer speichert bisher keine Fotos. `NativeCapture` liefert neu kodierte JPEG-Bytes für die Mahlzeit-Schätzung. Vollständiger Auftrag mit Entscheidungen und Belegen: #1216.

## Decisions

- **Der Dateiname ist der einzige Index:** `progress-photos/<Konto-ID>/<JJJJ-MM-TT>_<front|side|back>_<ms>.jpg` unter Application Support. Eine Datenbankzeile daneben könnte von der Datei abweichen und bräuchte eine Migration.
- **Zeitstempel im Namen:** Ersetzen schreibt zuerst die neue Datei und löscht dann die alte. Bricht das dazwischen ab, gilt der höchste Zeitstempel, und das nächste Laden entfernt die ältere. Löschen entfernt die älteren zuerst, damit nie eine alte Fassung wieder erscheint.
- **Swift schreibt:** Nur dort lassen sich Neukodierung ohne Metadaten, atomares Schreiben und die Schutzklasse „complete“ in einem Schritt setzen. Dart nennt den Zielpfad.
- **Ein Zugriff nach dem anderen je Konto.** Laden räumt fremde Dateien im Ordner weg, etwa Reste eines abgebrochenen Schreibens, und darf dabei keinen laufenden Schreibvorgang treffen. Das Schließen des Kontos wartet auf den laufenden Zugriff und lehnt spätere ab. So entsteht nach einer Kontolöschung kein Foto mehr, auch wenn die Kamera noch offen war.
- **Keine Vorschaudateien.** Kacheln dekodieren das Original verkleinert. Löschen, Ersetzen und das Schließen des Kontos leeren den Bildspeicher der App.
- **Kontolöschung** entfernt den Fotoordner vor der Datenbank im selben Schritt. Scheitert eines davon, bleibt der Checkpoint, und der nächste Start versucht es erneut.
- **Kein Zugriff für Assistenten:** neue Ausnahme der Parität in `backend.instructions.md`, weil die Fotos das iPhone nach Entscheidung des Nutzers nie verlassen.

## Risks / Trade-offs

- Ohne iPhone-Backup sind die Fotos nach dem Löschen der App weg. Die Seite sagt das.
- Metadaten, Größe und Schreibweg prüft ein XCTest im Simulator; die Schutzklasse wirkt nur auf einem echten Gerät und bleibt ein Nachweis nach dem Merge.

## Migration Plan

Keine. Der Ordner entsteht mit dem ersten Foto.
