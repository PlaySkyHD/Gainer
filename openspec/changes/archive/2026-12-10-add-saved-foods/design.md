## Context

Maßgeblich ist der Datenvertrag in #828 (Entscheidungen in #817). Vorbild für Ressource, Mutationen und App-Datenschicht sind die Gerichte (`ReusableMeal`): nutzergebundene Entität mit Version, Snapshot im Change Feed, Outbox-Mutation in der App, Drei-Wege-Merge und MCP-Schreiben über `IConnectorWriter`. Für Protokoll und Mindestversion dient `TrainingRestSettings` (Protokoll 12) als Vorbild.

## Goals / Non-Goals

**Goals:** Ressource `SavedFood` auf Server und in der App-Datenschicht, gleiche Regeln auf beiden Seiten (gemeinsame Fixture), MCP-Lesen und -Schreiben, Protokoll 13, Datenschutztext, Guidance und Skills.

**Non-Goals:** jede sichtbare Oberfläche und BLS-Kategoriezuordnung (#829), Milliliter, Weitergabe nach extern, Live-Verknüpfung von Einträgen mit gespeicherten Lebensmitteln.

## Decisions

### Datenmodell und Speicherung

- Tabellen `tracking.saved_foods`, `tracking.saved_food_portions` (Schlüssel `UserId`, `SavedFoodId`, `Position`) und `tracking.saved_food_barcodes` (Schlüssel `UserId`, `SavedFoodId`, `Position`, Index `UserId`, `Barcode`). Kindzeilen tragen wie Gericht-Bestandteile die `UserId` und hängen über `(UserId, SavedFoodId)` am Lebensmittel; Kontolöschung entfernt alle drei. Eigene Tabellen statt JSON, damit der Barcode-Lookup einen Index nutzt.
- Die Eindeutigkeit der Barcodes unter aktiven Lebensmitteln und die Grenze von 1.000 aktiven prüft der Handler. Sync-Push und Connector-Schreiben sperren vorher `sync.user_state` des Nutzers (`FOR UPDATE`), daher laufen Prüfung und Schreiben je Nutzer serialisiert; ein partieller Unique-Index ist nicht nötig. Verworfen: Unique-Index auf `(UserId, Barcode)`, weil archivierte Lebensmittel denselben Barcode behalten dürfen.
- Enums als Text: `Origin` (`Own`, `Bls`, `OpenFoodFacts`), `Category` (neun feste Werte, Reihenfolge laut Vertrag), `Status` (`Active`, `Archived`). `ResourceKind.SavedFood = 18`.
- Herkunft (`origin`, `sourceProvider`, `sourceCode`, `sourceRetrievedAtUtc`) wird beim Anlegen festgelegt und bleibt danach unverändert; der Server übernimmt beim Ändern die gespeicherten Werte.
- `valuesEditedByUser`: Der Client sendet seinen Wert mit. Der Server speichert `false` bei `Own`, sonst `gesendet ODER bisher gespeichert ODER Name, Marke oder ein Wert je 100 g weicht von der vorherigen Version ab`. So geht der Merker nicht verloren, wenn die App ein gemerktes Lebensmittel vor dem ersten Sync ändert und die Outbox Anlegen und Ändern zu einem Anlegen zusammenfasst. MCP sendet `true` beim Merken eines Eintrags, dessen Quelle schon den Zusatz „ (von dir geändert)“ trägt, und beim Anlegen, wenn angegebene Name, Marke oder Werte von der Quelle abweichen, gerundet auf 0,01 wie gespeichert; sonst `false`. Spätere Änderungen erkennt der Server selbst.

### Grenzen (Abweichung vom Issue-Text)

- Name 1–200 Zeichen wie im Vertrag. **Marke höchstens 160 Zeichen statt 200**: Einträge und Gericht-Bestandteile nehmen auf dem Server höchstens 160 Zeichen Marke an (`NutritionEntryInput`, `ReusableMealComponentDraft`). Mit 200 erzeugte die Snapshot-Regel aus einem gültigen Lebensmittel einen ungültigen Eintrag. Die Begrenzung folgt aus der Vertragsregel „Snapshot ergibt einen Eintrag“ und ist im Issue dokumentiert.
- Aus demselben Grund **Portionsgewicht höchstens 5.000 g statt 10.000 g** (`NutritionPortion.MaxPieceGrams`; die Portion wird im Snapshot zum Stückgewicht) und **`sourceProvider` höchstens 45 statt 80 Zeichen**: Die Quelle von Einträgen und Bestandteilen ist eine Spalte mit 64 Zeichen (`NutritionLimits.MaxSourceProviderLength`), und der Zusatz „ (von dir geändert)“ hat 19 Zeichen. Praktisch kommen nur „BLS 4.0“ und „Open Food Facts“ vor; die Nutzeroberfläche zeigt keine dieser Grenzen.
- Die App prüfte Einträge bisher mit 160 Zeichen Produktname und 120 Zeichen Marke, Gericht-Bestandteile mit 160 Zeichen Name. Sie übernimmt die Servergrenzen (200 und 160), damit ein Snapshot mit langem Namen auch lokal gültig ist; das lockert nur die lokale Prüfung.
- Werte je 100 g und Portionsgramm rundet `SavedFoodDraft.Create` wie die numeric(…, 2)-Spalten auf zwei Nachkommastellen (Mitte von null weg), die App mit `roundNutrition`, jeweils vor Prüfung und Vergleich. Sonst hielten Datenbank, Änderungsfeed und App verschiedene Werte, und `valuesEditedByUser` würde beim nächsten Speichern fälschlich gesetzt.
- Plausibilität zusätzlich zu `NutritionLimits.ValidatePer100Grams`: kcal höchstens 950, je Makro höchstens 100 g, Summe der Makros höchstens 105 g je 100 g. Konstanten `MaxSavedFoods = 1000`, `MaxSavedFoodNameLength = 200`, `MaxSavedFoodBrandLength = 160`, `MaxSavedFoodPortions = 10`, `MaxSavedFoodBarcodes = 5`, `MaxSavedFoodPortionLabelLength = 40`, `MaxSavedFoodKilocaloriesPer100Grams = 950`, `MaxSavedFoodSourceProviderLength = 45`, `SavedFoodBlsCodeLength = 7`; das Portionsgewicht nutzt `NutritionPortion.MaxPieceGrams` (5.000 g).
- Feldschlüssel der Validierung (gleich in App und Server, Fixture): `name`, `brand`, `category`, `kilocaloriesPer100Grams`, `proteinGramsPer100Grams`, `carbohydrateGramsPer100Grams`, `fatGramsPer100Grams`, `fiberGramsPer100Grams`, `saltGramsPer100Grams`, `caffeineMilligramsPer100Grams`, `macroSum`, `portions`, `barcodes`, `source`, `origin`.

### Sync

- Snapshot im Change Feed (Web-JSON, Enums als Text): `savedFoodId`, `origin`, `sourceProvider`, `sourceCode`, `sourceRetrievedAtUtc`, `valuesEditedByUser`, `name`, `brand`, `category`, `per100Grams` (`kilocalories`, `proteinGrams`, `carbohydrateGrams`, `fatGrams`, `saltGrams`, `fiberGrams`, `caffeineMilligrams`), `portions` (`label`, `grams`), `barcodes`, `status`, `createdAtUtc`, `updatedAtUtc`, `version`. Die App speichert ihn ohne `version` und `savedFoodId` als Arbeitskopie.
- `saveSavedFood`: `savedFoodId`, `baseVersion` und dieselben Felder ohne Status und Zeitstempel. Basis 0 legt an; auf einem archivierten Lebensmittel stellt es wieder her. `archiveSavedFood`: `savedFoodId`, `baseVersion`. Die App wählt die Operation wie bei Gerichten über `status`.
- Konflikte: `saved_food_barcode_taken` (Problem-Erweiterungen `savedFoodId` und `name` des anderen aktiven Lebensmittels) und `saved_food_limit_reached` kommen als 409 mit eigenem Code. Die App hält sie wie andere 409 als Konflikt fest und behält den lokalen Stand; nichts wird verworfen. `saved-food` gehört zu `forceableAggregateTypes`, weil der Mutationsbody der Arbeitskopie entspricht: Nach dem Beheben (anderes Lebensmittel archivieren, Barcode entfernen) sendet „Lokalen Stand erzwingen“ den aktuellen Stand. Das Zusammenfassen in der Outbox fasst ein Archivieren nie in ein wartendes Anlegen (Status `Archived` wie heute `isArchived`) und nie in wartende Änderungen, denn `archiveSavedFood` sendet nur ID und Basis. Aus demselben Grund ersetzen Erzwingen, Selbstheilung und das Zusammenführen mit einer fremden Änderung ein archiviertes Lebensmittel, vor dessen Archivieren ein Anlegen oder Speichern wartete, durch zwei Einträge: den Stand als aktiv, dann das Archivieren mit nachgezogener Basis (`replacementMutations`). Die App übernimmt `savedFoodId` und `name` aus der Problem-Antwort in die Konfliktdetails, damit #829 das andere Lebensmittel nennen kann. Ein Snapshot mit unbekannter Herkunft, Kategorie oder sonst ungültigen Werten bricht den Pull wie bei Trainingstypen mit „Update nötig“ ab.
- Drei-Wege-Merge `saved-food`: Felder je Feld, `portions` und `barcodes` als ein Wert, `per100Grams` rekursiv. Archiviert nur die fremde Seite, während eigene Änderungen warten, ist es ein Konflikt (wie bei Gerichten). Hat das Telefon selbst auch archiviert, gehen die zusammengeführten Änderungen und das Archivieren als zwei Einträge hinaus; der Server reaktiviert beim Speichern und archiviert danach wieder. `valuesEditedByUser` bleibt nach dem Merge `true`, wenn eine Seite `true` hat.
- Protokoll 13: `SyncProtocol.SavedFoodsVersion = 13`, `SyncResourceProtocol.ProtocolThirteen`, `MinimumVersions[SavedFood] = 13`, App `nativeSyncProtocolVersion = 13`. Haben #804, #819 oder #820 vorher eine höhere Nummer gemergt, nimmt dieser Change beim Merge die nächste freie.

### Standardmenge und Snapshot

- Standardmenge: jüngster eigener Eintrag in der Reihenfolge von „Zuletzt verwendet“ (Tag absteigend, Mahlzeit absteigend, Position absteigend), dessen Quell-Barcode einer der Barcodes ist; bei Lebensmitteln ohne Barcode mit gleichem Namen und gleicher Marke (getrimmt, ohne Groß-/Kleinschreibung). Ergebnis Gramm und Stückzahl dieses Eintrags. Ohne Treffer erste Portion mit Stückzahl 1, ohne Portion 100 g.
- Snapshot: `productName = name`, `brand`, Werte je 100 g, `basisGrams = 100`; `provider` „Eigenes Lebensmittel“ bei `Own`, sonst `sourceProvider` und bei `valuesEditedByUser` mit Zusatz „ (von dir geändert)“; `barcode` = gescannter, sonst erster, sonst keiner; `retrievedAtUtc = sourceRetrievedAtUtc`; Portion als Stückgewicht und Stückzahl. Katalog-Herkunft verlangt einen `sourceProvider` (Validierung), daher braucht der Snapshot keinen Ersatzwert. Der Snapshot trägt keine Referenz.
- Fixture `contracts/fixtures/saved-foods.json` mit Fällen für Validierung (Grenzen knapp darunter, genau, knapp darüber), Standardmenge, Snapshot und `valuesEditedByUser`; App- und Server-Tests lesen dieselben Fälle.

### MCP

- `list_saved_foods(query?, category?, includeArchived=false, offset=0, limit=50)`: Teiltext in Name oder Marke, ohne Groß-/Kleinschreibung, ä/ö/ü/ß als ae/oe/ue/ss; sortiert nach Kategorie-Reihenfolge, dann Name (ohne Groß-/Kleinschreibung), dann ID. Liefert `total`, alle Vertragsfelder und `defaultAmount`.
- `save_saved_food`: ohne `savedFoodId` anlegen ohne Bestätigung aus Feldern, `fromBarcode` (zuerst eigene aktive, dann Open Food Facts) oder `fromRecentEntryId`; mit `savedFoodId` ändern oder wiederherstellen mit `confirmationToken`. Neuer Status `AlreadySaved` für einen schon gespeicherten Barcode. Geänderte Werte ohne Angabe bleiben wie gespeichert; Listen (`portions`, `barcodes`) ersetzen den gespeicherten Wert nur, wenn sie angegeben sind.
- `archive_saved_food` mit `confirmationToken`.
- `get_food_by_barcode` prüft zuerst eigene aktive gespeicherte Lebensmittel ohne externen Aufruf und liefert dann `savedFoodId` und Quelle „Gespeichert“. `search_foods` liefert `savedMatches` (bis 5, Regel wie `list_saved_foods.query`) vor den unveränderten Katalogtreffern.
- `log_food(savedFoodId)` und `SavedMealComponentInput.SavedFoodId` erzeugen Snapshots; ohne Menge gilt die bisherige Regel (Standardmenge des gespeicherten Lebensmittels). Mit `savedFoodId` schreiben sie mit Mindestprotokoll 13, sonst unverändert.
- Ein Fehlschlag (Barcode vergeben, Grenze) wird zu einer Tool-Meldung mit dem Namen des anderen Lebensmittels bzw. der Grenze.
- Spec-Struktur: Die Anforderungen „Lesende Tools“ und „Schreiben nur mit aktueller App“ der Spec `ai-connector` liegen mit 499 bzw. 490 Zeichen an der Grenze von 500. Statt sie zu ändern, bringen die neuen Anforderungen „Gespeicherte Lebensmittel lesen über MCP“ und „… schreiben über MCP“ Werkzeugliste und Protokoll-13-Sperre selbst mit (wie „Pausenvorgaben ändern“). `save_saved_food` gilt beim Anlegen als anhängendes Tool (`ConnectorWriteDeduplicator`).

### App-Datenschicht

- `lib/domain/models/nutrition/saved_food.dart`: Modell mit Validierung, Kategorien mit deutschen Namen, Standardmenge, Snapshot, `valuesEditedByUser`, Suche.
- `lib/data/repositories/nutrition/saved_food_repository.dart` enthält die Logik; `NutritionRepository` (bereits über 1.600 Zeilen) reicht die im Issue genannten Methoden durch: `watchSavedFoods`/`listSavedFoods` (aktiv, optional archiviert), `findSavedFoodByBarcode` (nur aktive, lokal), `saveSavedFood`, `archiveSavedFood`, `restoreSavedFood`, `defaultAmountFor`, `entryDraftFromSavedFood`. Lokal prüft es dieselben Grenzen und die Barcode-Eindeutigkeit und wirft `SavedFoodRejectedException` mit dem Servercode.

## Risks / Trade-offs

- Parallele Protokollerhöhungen (#804, #819, #820) → beim Merge Nummer auf aktuellem `main` neu bestimmen, alle Konstanten und Tests gemeinsam setzen.
- Standardmenge liest die ganze Ernährungshistorie (wie `list_recent_foods`) → für `list_saved_foods` einmal je Aufruf, nicht je Lebensmittel.
- Konflikt bei vergebenem Barcode für ein nie synchronisiertes Lebensmittel bietet nur „Lokalen Stand erzwingen“ → #829 zeigt den Grund und den Weg zum Bearbeiten.
