# Tasks

## 1. Fachregeln und Lesemodell

- [ ] 1.1 BLS-Kategoriezuordnung, Herkunft aus einer Quelle und Abgleich Auswahl ↔ gespeichert in `saved_food_catalog.dart`; Unit-Tests je Tabellenzeile und Grenzfälle E1/E4, H6, K7/K8, Kleinschreibung, ohne Code, Zusatz „von dir geändert“ (`test/domain/models/nutrition/saved_food_catalog_test.dart`)
- [ ] 1.2 Fabrik `SavedFood(...)` mit `valuesEditedByUser`; Test, dass der Wert bei Katalog-Herkunft erhalten bleibt und bei `Own` falsch ist
- [ ] 1.3 `NutritionFood.catalogCode` aus der lokalen Suche; `NutritionSnapshot.savedFoods` und `savedFoodAmounts` in `NutritionRepository.read`; Repository-Test mit aktivem, archiviertem und Standardmenge aus einem Eintrag
- [ ] 1.4 Formularmodell `saved_food_form_model.dart` (Feldtexte → `SavedFood` oder Feldfehler mit Grenzen, fehlende Makros bleiben fehlend); Unit-Tests

## 2. ViewModel

- [ ] 2.1 Gespeicherte Lebensmittel speichern, archivieren, wiederherstellen mit Fehlercodes; Barcode zuerst gespeichert, offline erlaubt, „Offline nicht gefunden“; Tests mit Netz-Fake, der jeden Aufruf als Fehler wertet

## 3. Hinzufügen-Sheet

- [ ] 3.1 Startseitenzeile mit Anzahl vor „Gespeicherte Gerichte“, Barcode-Kachel und -Knopf offline aktiv, Offline-Zeile ohne Barcode; Widget-Tests Reihenfolge und Offline
- [ ] 3.2 Modus `saved`: Suche, Gruppierung, „+“ mit „Rückgängig“, Tipp → Mengenschritt, leer, keine Treffer, „In allen Lebensmitteln suchen“, Wischen mit Rückfrage und Abbrechen, Kontext-Sheet, VoiceOver-Aktionen, „+“ und „Fertig“ im Kopf; Widget-Tests
- [ ] 3.3 Lesezeichen im Mengenschritt: setzen mit Kategorie nach Zuordnung, „Ändern“ mit Aktionsblatt, entfernen mit „Rückgängig“, ungültige Werte → Formular, VoiceOver, Quellenzeile „Gespeichert · …“; Widget-Tests
- [ ] 3.4 Suche: Gruppe „Gespeichert“ (bis 5) unter „Alle“, Dublettenregel, Lesezeichen in „Lebensmittel“ und „Marken“; Widget-Tests
- [ ] 3.5 Barcode: gespeicherter Treffer → Mengenschritt ohne externen Aufruf (online und offline), „Produkt nicht gefunden“ und „Offline nicht gefunden“ mit „Als eigenes Lebensmittel anlegen“; Widget-Tests

## 4. Formular

- [ ] 4.1 Formular „Eigenes Lebensmittel“/„Lebensmittel bearbeiten“: Felder, Kategorie-Aktionsblatt, Portionen, Barcodes, Fehler am Feld beim Verlassen, „Sichern“ erst gültig, Rückfrage beim Abbrechen nur mit Änderungen, Quelle über den Feldern, Dezimaltastatur; Widget-Tests
- [ ] 4.2 Fehlercodes `saved_food_barcode_taken` mit „Anzeigen“ und `saved_food_limit_reached`; „Etikett scannen“ füllt die Felder, offline deaktiviert mit Grund; nach „Sichern“ Mengenschritt bzw. Liste; Widget-Tests einschließlich unbekannter Barcode → Formular → Eintrag mit Barcode → erneuter Scan findet ihn

## 5. Bibliothek und Gericht-Editor

- [ ] 5.1 Umbenennung „Bibliothek“ (Menü und Titel), Abschnitt „Lebensmittel“ mit Anlegen, Liste (Tipp → Bearbeiten) und „Archiviert“ (Wiederherstellen per Wischen und Kontext-Sheet, Fehlermeldung bei vergebenem Barcode); bestehende Tests auf den neuen Namen; Widget-Tests
- [ ] 5.2 Gericht-Editor: gespeicherte Lebensmittel als Bestandteil, Snapshot bleibt nach Änderung; Widget-Test
- [ ] 5.3 Über den Sync eingetroffenes Lebensmittel erscheint nach dem Neuladen in der Liste; Widget-Test

## 6. Bedienhilfen, Goldens und Abschluss

- [ ] 6.1 Text-Skalierung 1,3/1,5/2,0 für Liste, Mengenschritt mit Lesezeichen und Formular; Ziele ≥ 44 × 44; Widget-Tests
- [ ] 6.2 Goldens mit fester Uhr: Liste, leer, Mengenschritt mit Lesezeichen, Nicht-gefunden, Formular mit Fehler, Bibliothek; geänderte Goldens der Startseite neu erzeugen (x86-64-Linux)
- [ ] 6.3 `flutter analyze`, `dart format`, Komplexitätsprüfung, betroffene Testordner, Screenshot-Szenarien auf den neuen Namen; `openspec validate --specs --strict` nach dem Archiv
