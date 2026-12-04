## 1. Nachweis

- [x] 1.1 Produktionslog (2026-12-04, 02:09–02:26 UTC) und Reproduktion belegen `503` von `cgi/search.pl` bei `200` für `/api/v3/product`, sowie `count: 0` für „Erbsen Möhren Dose“ gegenüber 6 Treffern im Suchdienst.
- [x] 1.2 Neue Tests in `OpenFoodFactsCatalogTests` und `GainerFoodToolsTests` ohne Fix rot (12 fehlgeschlagen).

## 2. Umsetzung

- [x] 2.1 `OpenFoodFactsCatalog.SearchAsync` fragt den Suchdienst über `SearchBaseUrl` ab, liest `hits` und Markenlisten (`SearchUsesTheSearchServiceAndSkipsMalformedHits`).
- [x] 2.2 Suchtext auf Wörter reduziert, leerer Rest ohne Anfrage (`SearchTextCannotBreakTheSearchQuerySyntax`, `SearchTextWithoutWordsReturnsNoProductsWithoutProviderRequest`); Drosselseite bleibt temporärer Fehler (`SearchThrottlePageIsATemporaryUnavailableProvider`).
- [x] 2.3 `search_foods` meldet die Ursache ohne Anbieterdetails, Barcode-Meldungen unverändert (`SearchFailuresNameTheirCauseWithoutProviderDetails`, `BarcodeFailuresKeepTheirMessages`).
- [x] 2.4 Qualitätshinweis `energy_units_mismatch` (`KilocaloriesThatContradictKilojoulesAreFlagged`).

## 3. Validierung

- [x] 3.1 `OpenFoodFactsCatalogTests`, `GainerFoodToolsTests`, `ExternalHttpClientPipelineTests`, `ConnectorFlowTests`, `NutritionApiControllerTests` grün; Live-Abruf der Suchen aus dem Vorfall liefert Produkte; `openspec validate --strict`.
