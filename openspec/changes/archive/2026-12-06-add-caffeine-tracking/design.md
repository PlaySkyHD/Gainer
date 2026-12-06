# Design

## Kontext

Vorbilder: `add-fiber-tracking` (optionaler Nährwert durch Modell, Migration, Sync, OFF, Anzeige, MCP) und `add-nutrition-entry-time` (Uhrzeit `LocalTime` je Eintrag). Das Profil ist tabellengetrieben (`UserProfileFieldRules`); neue Felder brauchen je Flag, Wire-Name, Lese- und Kopierregel.

## Entscheidungen

### D1 Nährwert Koffein
`NutritionEntryValues` erhält `CaffeineMilligrams` und `CaffeineMilligramsPerBasis`, Gerichtsbestandteile `CaffeineMilligrams` und `CaffeineMilligramsPer100Grams`, `NutritionPer100Grams`/`NutritionTotals` je `CaffeineMilligrams`. Skalieren, Summieren und `CopyValuesFrom` wie Ballaststoffe. Grenze pro 100 g 0–100 000 mg (`NutritionLimits.MaxCaffeineMilligramsPer100Grams`), negative Werte ungültig. Spalten `numeric(12,2)`, damit 100 000 mg pro 100 g bei der größten erlaubten Menge in die Spalte passt; die Validierung hält die Werte vor der Datenbank in Grenzen.

### D2 Kompatibilität
Wie Ballaststoffe: Payloads ohne Koffein werden angenommen, der Wert bleibt leer; die App sendet die Felder nur mit Wert. Ein Tag, den eine ältere App speichert, verliert damit die Koffeinwerte seiner Einträge (Regel der Ballaststoffe).

### D3 Quellen
- OFF: `caffeine_100g` ist laut OFF-Schema in g normiert; × 1000 ergibt mg pro 100 g. Negativ oder über 100 g → leer. Die abgefragte Feldliste ändert sich nicht (`nutriments` ist schon dabei).
- Richtwerte: eine Tabelle `caffeineReferenceValues` in der App, nur für die BLS-Codes `N410100` 45, `N411100` 133, `N630000` 22,5, `N610100` 15, `N330000` 10,6, `N331000` 10,6, `S570000` 50, `S539900` 20 (mg pro 100 g, ml ≈ g), Quelle BfR-FAQ Koffein nach EFSA 2015. Die Lizenzseite nennt die Quelle.
- Manuell: Feld „Koffein (mg pro 100 g)“ unter Ballaststoffe/Salz.

### D4 Abbaukurve
Eine Formel in `Gainer.Core.Nutrition.CaffeineCurve` und in der App (`domain/models/nutrition/caffeine_curve.dart`), geprüft gegen dieselbe Fixture:
- Zeit in Minuten ab 00:00 des gewählten Tags; Vortageseinträge mit Minute − 1440. Gerechnet wird mit Wanduhrzeit ohne Sommerzeitkorrektur (Vereinfachung, wie die Uhrzeit der Einträge selbst).
- Restmenge(t) = Σ dᵢ · 0,5^((t − tᵢ) / 60 / h) über Einträge mit Koffein und tᵢ ≤ t (Gleitkomma `double`).
- Anzeige auf ganze mg, 0,5 aufrunden (`MidpointRounding.AwayFromZero`, Dart `round()`).
- Schlafenszeit vor 12:00 gilt als nach Mitternacht (Minute + 1440). Die Kurve reicht bis max(24:00, Schlafenszeit + 1 h). Einträge des Folgetags zählen nicht.
- Hinweise: Toleranz, wenn die gerundete Restmenge zur Schlafenszeit größer als die Toleranz ist; Tagesmenge, wenn die Tagessumme des gewählten Tags 400 mg übersteigt.
- Standard-Toleranz 30 mg ist eine eigene Ableitung: Gardiner et al. 2023 (Sleep Med Rev 69:101764) nennen 8,8 h nach 107 mg bzw. 13,2 h nach 217,5 mg; bei 5 h Halbwertszeit verbleiben rechnerisch 31–35 mg. Das steht als Kommentar an der Konstante, nicht als Studienwert.

### D5 Einstellungen am Profil
`UserProfile` erhält `CaffeineHalfLifeHours` (`numeric(3,1)`, 1,5–10 in 0,5-Schritten), `CaffeineBedtime` (`time`, ganze Minuten) und `CaffeineToleranceMilligrams` (`int`, 0–200 in 5er-Schritten), Flags 64/128/256, Wire-Namen `caffeineHalfLifeHours`, `caffeineBedtime` („HH:mm“), `caffeineToleranceMilligrams`. Leer heißt Standard; die wirksamen Werte liefert `CaffeineSettings.Effective`. Damit Konstruktoren unter sieben Parametern bleiben, bündelt `UserProfileValues` die drei Werte in `CaffeineSettingsValues? Caffeine`. Ältere Apps nennen die Felder nicht in `explicitFields` und überschreiben sie daher nicht.

### D6 App-Oberfläche
Die Zeile „Koffein“ steht als eigene Zeile direkt unter der Tageskarte (die Karte ist als Ganzes tippbar und öffnet die Ziele; eine tippbare Zeile darin würde das mit auslösen) und erscheint nur, wenn der Tag oder der Vortag Koffein enthält; dafür lädt das View-Model den Vortag lokal mit. Das Sheet zeichnet die Kurve mit einem eigenen `CustomPainter` nach Vorbild `cardio_heart_rate_chart.dart` (Abtastung alle 10 Minuten), Schlafenszeit als senkrechte, Toleranz als waagrechte gestrichelte Linie mit Beschriftung, sodass Farbe keine Information allein trägt. Das Diagramm ist für VoiceOver ein Element mit Zusammenfassung. Die Einstellungen stehen als Gruppe „Koffein“ auf „Persönliche Daten“ und sind aus dem Sheet über „Einstellungen“ erreichbar; dort öffnet sich eine Seite „Koffein“ mit denselben drei Zeilen.

### D7 MCP
`get_caffeine(date?)` rechnet serverseitig mit `CaffeineCurve` aus den Einträgen des Tags und des Vortags und den wirksamen Einstellungen; Stundenwerte von 00:00 bis zum Kurvenende (`time` „HH:mm“, `nextDay`, `milligrams`); `hints` bündelt Toleranz-, Tagesmengen- und Schätzungshinweis, `settings` gespeicherte und wirksame Einstellungen (dieselbe Form als `caffeine` in `get_profile`). Nutzerbindung über die bestehenden Abfragen der Sitzung.

## Risiken

- Sommerzeitwechsel verschiebt die Vortagswerte um eine Stunde; bewusst vernachlässigt.
- Gleitkomma in App und Server: Die Fixture meidet Werte nahe x,5 und prüft beide Seiten.
