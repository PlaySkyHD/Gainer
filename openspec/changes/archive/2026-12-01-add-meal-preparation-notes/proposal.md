## Why

Zu einem gespeicherten Gericht gehört oft, wie es zubereitet wird (z. B. „Heißluftfritteuse 190 °C, 26 Minuten, nach der Hälfte wenden“). Heute passt das nur in die kurze Beschreibung (#408).

## What Changes

- Neues optionales Feld **Zubereitung** an Gerichten: mehrzeilig, höchstens 4.000 Zeichen, leer oder nur Leerzeichen wird zu `null`, sonst getrimmt, Zeilenumbrüche bleiben.
- Server: `PreparationNotes` an Entität, Entwurf, Snapshot, Sync-Payload `saveReusableMeal`, Antwort-DTO (additiv) und Migration `AddReusableMealPreparationNotes`.
- App: Feld im Gericht-Editor unter „Beschreibung“, Karte „Zubereitung“ im Sheet „Gericht eintragen“, Symbol „Mit Zubereitung“ in der Bibliothekszeile; Duplizieren übernimmt, „Aus Tag erstellen“ setzt keine.
- Die Zubereitung wird nicht in Tagebucheinträge oder Tagesvorlagen kopiert.
- MCP: `list_saved_meals` liefert `preparationNotes`, `save_saved_meal` setzt sie; ohne Parameter bleibt der Wert erhalten.
- Kein Protokoll-Bump: Alte App-Versionen können das Feld beim Speichern leeren (wie bei Ruhepuls/HRV und Ballaststoffen).

## Capabilities

### Modified Capabilities

- `reusable-meals`: optionale Zubereitung, nicht Teil der Deep Copy.
- `ai-connector`: Zubereitung in `list_saved_meals` und `save_saved_meal`.

## Impact

Core (`ReusableMeals`, `NutritionLimits`), Infrastructure (Migration, Handler, Sync), Api (Controller, MCP, Skill-Text), Contracts, App (`domain/models/nutrition`, Sync-Codec, Repository, Ernährungs-UI). Additive Migration, additive OpenAPI-Änderung.
