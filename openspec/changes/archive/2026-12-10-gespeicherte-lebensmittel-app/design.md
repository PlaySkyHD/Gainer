# Design

## Context

#828 liefert Datenvertrag, Validierung, Sync und die App-Datenschicht (`SavedFood`, `SavedFoodRepository`, `NutritionRepository.watchSavedFoods/listSavedFoods/findSavedFoodByBarcode/saveSavedFood/archiveSavedFood/restoreSavedFood/defaultAmountFor/entryDraftFromSavedFood`). Die Oberfläche fehlt. Das Hinzufügen-Sheet lebt in `nutrition_screen_cupertino.dart` (Modi `_NutritionEntryMode`, Mengenschritt `_AmountStep`, `_FoodChoice`) mit Part-Dateien; die Planungsseite heißt „Gerichte und Vorlagen“. Lokale BLS-Treffer tragen heute keinen BLS-Code, und der Barcode-Weg ist ohne Verbindung gesperrt.

Design, Screens und Entscheidungen stehen in #829 und #817 (Entwurf „foods-817“, bestätigt 2026-12-10). Dieser Change setzt sie um, ohne Server, Sync oder MCP zu ändern.

## Goals / Non-Goals

**Goals:** die 14 bestätigten Screens; Lesezeichen, Liste, Formular, Barcode-Vorrang offline, Bibliothek, Gericht-Editor; Tests und Goldens.

**Non-Goals:** Änderungen am Vertrag aus #828, neue Kategorien, Milliliter, Produktfotos, neue Animationen.

## Decisions

### UI

- **Dateien:** Die Seiten brauchen private Bausteine des Sheets (`_FoodChoice`, `_AmountStep`, `_FormPage`, `_ToolKey`). Sie kommen deshalb als Part-Dateien dazu: `nutrition_saved_food_list.dart` (Liste, Zeilen, Zustände, Archiv), `nutrition_saved_food_form.dart` (Formular) und `nutrition_saved_foods.dart` (Abläufe: Lesezeichen, Barcode, Bibliothek). Reine Regeln liegen testbar außerhalb: `domain/models/nutrition/saved_food_catalog.dart` (BLS-Zuordnung, Herkunft aus einer Quelle, Abgleich mit gespeicherten) und `ui/features/nutrition/saved_food_form_model.dart` (Feldwerte → `SavedFood` oder Feldfehler mit Grenzen aus `SavedFoodLimits`).
- **Neuer Modus `saved`** im Sheet: Kopf mit „+“ (öffnet das Formular) und im Modus „Mehrere hinzufügen“ „Fertig“; keine eigene Hauptaktion.
- **Formular** als Vollbild über dem Sheet wie Gericht- und Etikett-Editor (`_FormPage`, Root-Navigator). Es liefert die ID des gesicherten Lebensmittels; aus dem Hinzufügen-Ablauf folgt der Mengenschritt, aus der Bibliothek die Liste. „Etikett scannen“ nutzt den vorhandenen Etikett-Weg mit KI-Einwilligung und füllt nur die Felder. „Barcode scannen“ nutzt die Kamera ohne Nachschlagen (`NutritionViewModel.scanBarcodeOnly`, auch offline) und füllt das erste leere Barcode-Feld oder ein neues; ein schon eingetragener Barcode kommt nicht doppelt dazu.
- **Bestätigungen mit Aktion** („Ändern“ nach dem Merken, „Rückgängig“ nach dem Entfernen des Lesezeichens) zeigt der Screen direkt mit `showGainerConfirmation`; die zugehörigen ViewModel-Methoden setzen keine Erfolgsmeldung, damit keine zweite Kapsel erscheint. „+“ in der Liste nutzt den bestehenden Weg `addFood` mit `NutritionAddFeedback(undoable: true)`.
- **Bibliothek:** Menüpunkt und Titel „Bibliothek“ (bisher „Gerichte und Vorlagen verwalten“ bzw. „Gerichte und Vorlagen“). Die Liste in der Bibliothek ist dieselbe wie im Sheet, ohne „+“ je Zeile (kein Mahlzeit-Ziel); ein Tipp öffnet „Lebensmittel bearbeiten“. „Archiviert“ ist eine eigene Seite; Wischen zeigt „Wiederherstellen“ in Akzentfarbe ohne Rückfrage (nicht destruktiv), das Kontext-Sheet (Tipp oder langes Drücken) bietet dasselbe.
- **Lesezeichen:** im Kopf des Mengenschritts (die Seite hat eine eigene Hauptaktion, also kein „Fertig“). Ein Katalog-Treffer mit bekanntem Stückgewicht bekommt beim Merken die Portion „Stück“ mit diesem Gewicht, damit die Stückangabe erhalten bleibt. Bei einem gespeicherten trägt das Lesezeichen die VoiceOver-Aktion „Bearbeiten“; nach „Sichern“ ersetzt die neue Fassung über einen eigenen Callback (`replaceFood`) nur die Auswahl; Menge, Einheit und Uhrzeit bleiben, ohne Stückgewicht steht die Stückmenge in Gramm. Eine Auswahl über `pickFood` beginnt dagegen immer frisch, auch ein später Barcode-Treffer. „Rückgängig“ nach dem Entfernen meldet eine Abweisung und bleibt für einen weiteren Versuch stehen.
- **Startseite und Online-Wege:** Die Kachel „Barcode“ und der Knopf im Suchfeld sind auch offline aktiv; die Zeile unter den Kacheln nennt nur noch „KI-Schätzung und Etikett scannen“.

### Lokale Persistenz und Lesemodell

- `NutritionSnapshot` erhält `savedFoods` (alle, sortiert nach `compareSavedFoods`) und `savedFoodAmounts` (Standardmenge je aktivem). `NutritionRepository.read` berechnet beide aus demselben Durchlauf über alle Tage, den es für „Zuletzt verwendet“ ohnehin macht. Nach jeder Änderung und nach jedem Sync (bestehender `refresh`) lädt das ViewModel neu; so erscheinen per MCP angelegte Lebensmittel nach dem Sync.
- `NutritionFood.catalogCode` trägt den BLS-Code lokaler Treffer (nur Laufzeit, nicht im Eintrag gespeichert).
- `SavedFood.withValuesEditedByUser(bool)` markiert vor dem ersten Speichern geänderte Katalogwerte als „von dir geändert“ (Fixture-Fall `neu-vorher-bearbeitet`); die Fabrik `SavedFood(...)` behält ihre sieben Parameter (Sonar S107).

### Fachregeln

- **BLS-Zuordnung** nach Tabelle in #829; Präfix ohne Groß-/Kleinschreibung; unbekannt → „Sonstiges“.
- **Herkunft einer Auswahl:** Quelle `BLS…` → `Bls` (mit Code, falls bekannt), `Open Food Facts…` → `OpenFoodFacts` mit Abrufzeit, sonst `Own` ohne Quelle (wie `fromRecentEntryId` in #828). Ein Zusatz „ (von dir geändert)“ in der Quelle wird entfernt und setzt `valuesEditedByUser`.
- **Abgleich Auswahl ↔ gespeichert** (Lesezeichen gefüllt): gleiche ID, sonst gleicher BLS-Code, sonst ein gemeinsamer Barcode, sonst – nur bei einer Auswahl ohne Code und Barcode – bei gespeicherten ohne Code und Barcode gleicher Name und gleiche Marke (getrimmt, ohne Groß-/Kleinschreibung); ein Katalog-Treffer mit Code oder Barcode passt also nie über den Namen zu einem eigenen Lebensmittel. Eine BLS-Auswahl ohne Code (aus „Zuletzt verwendet“: Einträge speichern den Code nicht) passt über Name und Marke auch zu einem gemerkten BLS-Lebensmittel mit Code, sonst entstünde eine Dublette. Für die Dublettenregel der Suche gelten nur BLS-Code und Barcode, und nur gegen die angezeigten bis zu fünf gespeicherten Treffer: Ein umbenanntes oder weiter hinten stehendes gespeichertes Lebensmittel verdeckt seinen Katalog-Treffer nicht, er trägt dann das gefüllte Lesezeichen. Gespeicherte Treffer haben ihre ID als Key, weil Namen nicht eindeutig sind.
- **Barcode:** `lookupBarcode` fragt zuerst `findSavedFoodByBarcode` (lokal, alle Längen 4–32), dann online Open Food Facts; offline ohne Treffer → „Offline nicht gefunden“. Offline heißt ohne Online-Anbieter gestartet oder Verbindung während der Sitzung verloren (Open Food Facts meldet `network_error`). Der zuletzt gescannte Barcode füllt „Als eigenes Lebensmittel anlegen“ vor.
- **Lokale Suche** über gespeicherte mit eigener Funktion `searchSavedFoods` statt `FoodSearchIndex`: Dessen Tippfehler-Toleranz greift erst ab fünf Buchstaben, „skir“ fände „Skyr“ nicht. Name und Marke werden wie im Katalog mit `normalizeFoodText` gefaltet; jedes Suchwort trifft als Teilstring oder, ab vier Buchstaben, mit höchstens einer Änderung ein Wort oder dessen Anfang. Direkte Treffer stehen vor toleranten, innerhalb davon gilt die Listen-Reihenfolge.

### Sync, API, AI

Keine Änderung. Fehlercodes `saved_food_barcode_taken` und `saved_food_limit_reached` kommen lokal aus `SavedFoodRejectedException`; Konflikte nach dem Sync behandelt die bestehende Konfliktansicht aus #828.

## Risks / Trade-offs

- `nutrition_screen_cupertino.dart` berührt auch #819; Part-Dateien halten den Diff dort klein, Konflikte bleiben möglich.
- Die Liste baut alle Zeilen (höchstens 1.000 aktive) in einem `ListView` mit Kindern; bei üblichen Mengen unkritisch.
- Goldens der Startseite ändern sich durch die neue Zeile und werden auf x86-64-Linux neu erzeugt.
