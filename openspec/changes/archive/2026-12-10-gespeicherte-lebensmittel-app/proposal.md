# Gespeicherte Lebensmittel in der App

## Why

Seit #828 kennt Gainer gespeicherte Lebensmittel (eigene und gemerkte Katalog-Lebensmittel) mit Sync, Server und MCP, aber die App bietet dafür keine Oberfläche. Wer ein Produkt ohne Treffer in Open Food Facts kauft oder dieselben Lebensmittel oft isst, kann sie in der App weder anlegen noch merken; ein unbekannter Barcode bleibt bei jedem Scan „nicht gefunden“. Issue #829 (Parent #817) liefert die Oberfläche mit den am 2026-12-10 bestätigten Screens.

## What Changes

- Startseite des Hinzufügen-Sheets: Zeile „Gespeicherte Lebensmittel“ mit Anzahl direkt vor „Gespeicherte Gerichte“.
- Neue Seite „Gespeicherte Lebensmittel“: lokale, tippfehlertolerante Suche, Abschnitte je Kategorie, „+“ mit Standardmenge und „Rückgängig“, Wischen „Entfernen“ mit Rückfrage, Kontext-Sheet, Leer- und Kein-Treffer-Zustand.
- Lesezeichen im Mengenschritt für Treffer aus BLS, Open Food Facts, „Zuletzt verwendet“ und gespeicherte; Kategorie-Auswahl als Aktionsblatt; BLS-Kategoriezuordnung nach Code-Präfix.
- Suche „Alle“ zeigt zuerst die Gruppe „Gespeichert“ (bis 5, offline); Katalog-Dubletten mit gleichem BLS-Code oder Barcode erscheinen nicht doppelt; „Lebensmittel“ und „Marken“ markieren gespeicherte Treffer.
- Barcode: zuerst gespeicherte Lebensmittel, auch offline; „Produkt nicht gefunden“ bzw. „Offline nicht gefunden“ mit „Als eigenes Lebensmittel anlegen“. **BREAKING (Verhalten):** Barcode-Kachel und -Knopf sind ohne Verbindung nicht mehr gesperrt.
- Formular „Eigenes Lebensmittel“ / „Lebensmittel bearbeiten“ mit Feldprüfung, „Etikett scannen“, Portionen, Barcodes und den Fehlercodes `saved_food_barcode_taken` und `saved_food_limit_reached`.
- Planungsseite „Gerichte und Vorlagen“ heißt „Bibliothek“ und hat zuerst den Abschnitt „Lebensmittel“ mit Anlegen, Liste und Archiv (Wiederherstellen).
- Gericht-Editor: gespeicherte Lebensmittel sind über dasselbe Sheet als Bestandteil wählbar; Bestandteile bleiben Snapshots.

Non-Goals: Datenmodell, Grenzen, Sync, Server und MCP (#828); Milliliter; Produktfotos; weitere Kategorien.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `meal-tracking`: Startseite, Barcode-Ablauf, Trefferliste, Online-Wege, „Fertig“, Planungsseite und neue Anforderungen für Liste, Lesezeichen und Formular gespeicherter Lebensmittel.
- `food-catalog`: Barcode-Fallback „Als eigenes Lebensmittel anlegen“ und gespeicherter Barcode, Etikett füllt das Formular, Quelle gemerkter Katalog-Lebensmittel.
- `reusable-meals`: gespeicherte Lebensmittel als Bestandteil, Offline-Barcode, Name „Bibliothek“.
- `nutrition-day-templates`: Name „Bibliothek“ im Kontext-Sheet einer Vorlage.

## Impact

- App (Flutter): `nutrition_screen_cupertino.dart` und Part-Dateien, neue Dateien für Liste, Formular und BLS-Zuordnung, `nutrition_view_model.dart`, `NutritionSnapshot`/`NutritionRepository.read` (gespeicherte Lebensmittel und Standardmengen im Snapshot), `NutritionFood.catalogCode` für den BLS-Code lokaler Treffer, Fabrik `SavedFood` mit `valuesEditedByUser`.
- Keine API-, Server-, Sync- oder MCP-Änderung; keine neue Dependency; keine Protokollerhöhung.
- Security: Daten bleiben lokal im Konto des Nutzers und laufen über die bestehende Outbox (#828); kein externer Schreibweg. Das Etikett nutzt den bestehenden KI-Weg mit Einwilligung.
- Phase: private Kernjourney (Ernährung erfassen).
