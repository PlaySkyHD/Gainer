## 1. Fixture und Regel

- [x] 1.1 `contracts/fixtures/recent-foods.json` mit den Fällen Reihenfolge im Tag, Groß-/Kleinschreibung mit Umlaut, abweichende Nährwerte, anderer Barcode, manueller Eintrag, kein Unterfüllen, Portion je Mahlzeit aus älterem Tag mit Stück-Portion, weniger als `limit`. Test: Fixture-Tests in App und Server.
- [x] 1.2 Core-Regel `RecentFoods` mit `RecentFoodSnapshot`/`RecentPortion`; Fixture-Test `RecentFoodsFixtureTests` in `Gainer.UnitTests`.

## 2. Server

- [x] 2.1 `INutritionQueries.GetRecentFoodsAsync(limit)` ersetzt `GetRecentEntriesAsync`; volle Historie, Einträge mit ihrem Tag. Test: `NutritionPersistenceTests` gegen Postgres (Mahlzeit-Reihenfolge nicht alphabetisch, später geänderter alter Tag rückt nicht vor); gegen die alte Abfrage rot (6 statt 5 Lebensmittel, Reihenfolge nach ID).
- [x] 2.2 `NutritionController.Recent` gibt den neuesten Eintrag je Lebensmittel aus, Form unverändert. Test: `NutritionApiControllerTests`; `contracts/openapi/Gainer.Api.json` bleibt beim Build unverändert.
- [x] 2.3 `list_recent_foods` mit `lastPieces` und `byMeal` und neuer Beschreibung. Test: `ConnectorFlowTests`.
- [x] 2.4 `FoodSources.ResolveAsync` mit Zielmahlzeit; `log_food` reicht `meal` durch, `save_saved_meal` nimmt die letzte Portion. Test: `ConnectorFlowTests` mit zwei Nutzern (Menge je Mahlzeit, Stück-Portion, `save_saved_meal` mit Stück-Portion).

## 3. App

- [x] 3.1 Regel und Typen nach `lib/domain/models/nutrition/recent_foods.dart` ohne Verhaltensänderung. Test: `test/domain/nutrition/recent_foods_fixture_test.dart`.
- [x] 3.2 `recentFoods()` entfernen, Repository-Test auf `recentFoodUses()` umstellen. Test: `nutrition_repository_test.dart`, `flutter analyze`.

## 4. Abschluss

- [x] 4.1 `openspec validate --strict`, betroffene .NET- und Flutter-Tests grün.
