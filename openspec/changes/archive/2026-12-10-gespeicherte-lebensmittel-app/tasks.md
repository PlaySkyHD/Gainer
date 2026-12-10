# Tasks

## 1. Fachregeln und Lesemodell

- [x] 1.1 BLS-Kategoriezuordnung, Herkunft aus einer Quelle und Abgleich Auswahl ↔ gespeichert in `saved_food_catalog.dart`; Unit-Tests je Tabellenzeile und Grenzfälle E1/E4, H6, K7/K8, Kleinschreibung, ohne Code, Zusatz „von dir geändert“ (`test/domain/nutrition/saved_food_catalog_test.dart`)
- [x] 1.2 `SavedFood.withValuesEditedByUser` (Fabrik bleibt bei sieben Parametern); Test, dass der Wert bei Katalog-Herkunft erhalten bleibt und bei `Own` falsch ist
- [x] 1.3 `NutritionFood.catalogCode` aus der lokalen Suche; `NutritionSnapshot.savedFoods` und `savedFoodAmounts` in `NutritionRepository.read`; Repository-Test mit aktivem, archiviertem und Standardmenge aus einem Eintrag
- [x] 1.4 Formularmodell `saved_food_form_model.dart` (Feldtexte → `SavedFood` oder Feldfehler mit Grenzen, fehlende Makros bleiben fehlend); Unit-Tests

## 2. ViewModel

- [x] 2.1 Gespeicherte Lebensmittel speichern, archivieren, wiederherstellen mit Fehlercodes; Barcode zuerst gespeichert, offline erlaubt, „Offline nicht gefunden“; Tests mit Netz-Fake, der jeden Aufruf als Fehler wertet

## 3. Hinzufügen-Sheet

- [x] 3.1 Startseitenzeile mit Anzahl vor „Gespeicherte Gerichte“, Barcode-Kachel und -Knopf offline aktiv, Offline-Zeile ohne Barcode; Widget-Tests Reihenfolge und Offline
- [x] 3.2 Modus `saved`: Suche, Gruppierung, „+“ mit „Rückgängig“, Tipp → Mengenschritt, leer, keine Treffer, „In allen Lebensmitteln suchen“, Wischen mit Rückfrage und Abbrechen, Kontext-Sheet, VoiceOver-Aktionen, „+“ und „Fertig“ im Kopf; Widget-Tests
- [x] 3.3 Lesezeichen im Mengenschritt: setzen mit Kategorie nach Zuordnung, „Ändern“ mit Aktionsblatt, entfernen mit „Rückgängig“, ungültige Werte → Formular, VoiceOver, Quellenzeile „Gespeichert · …“; Widget-Tests
- [x] 3.4 Suche: Gruppe „Gespeichert“ (bis 5) unter „Alle“, Dublettenregel, Lesezeichen in „Lebensmittel“ und „Marken“; Widget-Tests
- [x] 3.5 Barcode: gespeicherter Treffer → Mengenschritt ohne externen Aufruf (online und offline), „Produkt nicht gefunden“ und „Offline nicht gefunden“ mit „Als eigenes Lebensmittel anlegen“; Widget-Tests
- [x] 3.6 Nach Review: Lesezeichen erkennt gemerkte BLS-Lebensmittel aus „Zuletzt verwendet“, kein Namenstreffer bei Code oder Barcode, gespeicherte Treffer mit ID als Key, Dublettenregel nur gegen angezeigte gespeicherte Treffer, Verbindungsverlust gilt als offline, „Rückgängig“ meldet eine Abweisung, VoiceOver „Bearbeiten“ am Lesezeichen (Menge, Einheit und Uhrzeit bleiben); Domain- und Widget-Tests

## 4. Formular

- [x] 4.1 Formular „Eigenes Lebensmittel“/„Lebensmittel bearbeiten“: Felder, Kategorie-Aktionsblatt, Portionen, Barcodes, Fehler am Feld beim Verlassen, „Sichern“ erst gültig, Rückfrage beim Abbrechen nur mit Änderungen, Quelle über den Feldern, Dezimaltastatur; Widget-Tests
- [x] 4.2 Fehlercodes `saved_food_barcode_taken` mit „Anzeigen“ und `saved_food_limit_reached`; „Etikett scannen“ füllt die Felder, offline deaktiviert mit Grund; nach „Sichern“ Mengenschritt bzw. Liste; Widget-Tests einschließlich unbekannter Barcode → Formular → Eintrag mit Barcode → erneuter Scan findet ihn
- [x] 4.3 „Barcode scannen“ im Formular, auch offline und ohne Dublette; Widget-Test

## 5. Bibliothek und Gericht-Editor

- [x] 5.1 Umbenennung „Bibliothek“ (Menü und Titel), Abschnitt „Lebensmittel“ mit Anlegen, Liste (Tipp → Bearbeiten) und „Archiviert“ (Wiederherstellen per Wischen und Kontext-Sheet, Fehlermeldung bei vergebenem Barcode); bestehende Tests auf den neuen Namen; Widget-Tests
- [x] 5.2 Gericht-Editor: gespeicherte Lebensmittel als Bestandteil, Snapshot bleibt nach Änderung; Widget-Test
- [x] 5.3 Über den Sync eingetroffenes Lebensmittel erscheint nach dem Neuladen in der Liste; Widget-Test

## 6. Bedienhilfen, Goldens und Abschluss

- [x] 6.1 Text-Skalierung 1,3/1,5/2,0 für Liste, Mengenschritt mit Lesezeichen und Formular; Ziele ≥ 44 × 44; Widget-Tests
- [x] 6.2 Goldens mit fester Uhr: Liste, leer, Mengenschritt mit Lesezeichen, Nicht-gefunden, Formular mit Fehler, Bibliothek; geänderte Goldens der Startseite neu erzeugen (x86-64-Linux)
- [x] 6.3 `flutter analyze`, `dart format`, Komplexitätsprüfung, betroffene Testordner, Screenshot-Szenarien auf den neuen Namen; `openspec validate --specs --strict` nach dem Archiv
