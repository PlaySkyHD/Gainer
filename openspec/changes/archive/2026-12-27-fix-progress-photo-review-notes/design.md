# Design

## Entscheidungen

- **Lesbarkeit der Kachel:** `ProgressPhotoImage` meldet beim Bauen über `onReadable`, ob die Datei lesbar ist. Die Seite merkt sich die Pfade unlesbarer Dateien. Ein neues Foto hat einen neuen Pfad, der Hinweis verschwindet also von selbst.
- **Alle löschen:** `deleteAll` geht von der ältesten zur neuesten Fassung und merkt sich Stellen, an denen das Entfernen scheiterte. Neuere Fassungen dort bleiben stehen, sonst erschiene die ältere wieder. Am Ende kommt der erste Fehler.
- **Künftiger Tag:** `showAddProgressPhoto` begrenzt den Tag auf heute. Das Formular zeigt ihn an, belegte Stellen fragen wie bisher. Geht die Uhr während der Auswahl zurück, prüft das Formular den Tag vor dem Schreiben erneut, auch beim Ändern. Statt still einen anderen Tag zu nehmen, nennt es den Grund, denn die Rückfrage zum Ersetzen galt dem alten Ziel.
- **Aufgeben einer Aufnahme:** `NutritionViewModel` zählt Lesevorgänge und weiß, ob einer noch auf die Plattform wartet. `abandonCapture` löst ihn beim Schließen ab; sein spätes Ergebnis ändert nichts mehr, das Bild wird geleert. Den nativen Rest beendet `beginCapture()` beim nächsten Versuch schon heute. Das Formular „Eigenes Lebensmittel“ gibt nur Aufnahmen auf, die nach seinem Öffnen begannen.

## Verworfen

- Erst der nächste Versuch löst das alte Laden ab: Ein Doppeltipp verdrängte eine Aufnahme mit noch offener Kamera, und ein geschlossenes Formular sendete sein Foto weiter.

## Datenschutz

Der Text ändert sich inhaltlich am 27. Dezember 2026; „Stand“ nennt dieses Datum bereits. Privacy Manifeste bleiben: Erhebung, Zwecke und Tracking sind unverändert.
