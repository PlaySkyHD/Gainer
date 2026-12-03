## Context

Die App rechnet „Zuletzt verwendet“ lokal in `NutritionRepository._recentFoodUses` über alle Tage. Der Server rechnet die Liste in `NutritionQueries.GetRecentEntriesAsync` mit anderer Reihenfolge, anderer Entdopplung und einem Fenster vor dem Entdoppeln. Leser auf dem Server sind `NutritionController.Recent`, `GainerFoodTools.ListRecentFoods` und `FoodSources.FromRecentAsync` (für `log_food` und `save_saved_meal`).

## Goals / Non-Goals

**Goals:** Eine Regel, gleiches Ergebnis in App und Server für denselben Datenstand, belegt durch eine gemeinsame Fixture.

**Non-Goals:** App-Darstellung, OpenAPI-Form, Sync.

## Decisions

- **Reine Funktion in Core** (`Gainer.Core/Nutrition/RecentFoods.cs`): Eingabe `(DateOnly LocalDate, NutritionEntrySnapshot Entry)`, Ausgabe `RecentFoodSnapshot(Newest, Last, ByMeal)` mit `RecentPortion(decimal Grams, decimal? Pieces)`. Testbar mit der Fixture ohne Datenbank. Verworfen: SQL-Window-Funktion; `Meal` ist als String gespeichert und sortiert in SQL alphabetisch.
- **Volle Historie, sortiert im Speicher:** Die Abfrage lädt die Einträge mit ihrem `LocalDate`, absteigend nach Tag. Der Snapshot des neuesten Eintrags braucht fast alle Spalten, auch die Summen für `GET /nutrition/recent`; eine engere Projektion spart kaum etwas. Mahlzeit (nach Enum-Wert) und Position sortiert die Regel. Nur so stimmen `ByMeal` und die Anzahl mit der App überein, die ebenfalls alle Tage liest. (Tag, Mahlzeit, Position) ist je Nutzer eindeutig, Gleichstände gibt es nicht.
- **Schlüssel:** `ToLowerInvariant()` für Name und Marke (App `toLowerCase()`), Barcode exakt. Die Fixture enthält einen Umlaut.
- **Standardmenge:** `FoodSources.ResolveAsync` erhält optional die Zielmahlzeit. Ohne Menge gilt `ByMeal[meal] ?? Last`; hat die Portion eine Stückzahl und der neueste Eintrag ein Stückgewicht, wird mit Stück gerechnet, sonst mit Gramm. `save_saved_meal` übergibt keine Mahlzeit.
- **`recentEntryId`** bleibt die ID des neuesten Eintrags je Lebensmittel; gesucht wird unter den 50 neuesten Lebensmitteln.
- **App:** Die Typen `RecentFood`/`RecentPortion` und die Regel ziehen nach `lib/domain/models/nutrition/recent_foods.dart`; das Repository exportiert die Typen weiter, damit die UI unverändert bleibt.

## Risks / Trade-offs

- Volle Historie kostet bei langen Historien mehr Lesezeit. Geladen werden nur die Einträge des Nutzers; der Aufruf ist selten (Assistent, Auflösen einer `recentEntryId`). Akzeptiert wie in der App.
