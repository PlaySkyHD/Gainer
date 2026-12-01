# Proposal

## Why

PR #402 hat 106 Dehn-, Mobilitäts-, Faszienrollen-, Cardio- und Konditionseinträge des exercises-dataset bewusst nicht in den Kraftkatalog übernommen: Als Alternativen würden sie Kraftübungen ersetzen, ihre Sätze würden ins Muskelvolumen zählen, und Satz × Wiederholung × Gewicht passt nicht zu ihnen. Dehnen, Mobilität und Faszienrolle brauchen einen eigenen, nur lesbaren Katalog (Teil von #407; die Erfassung im Training folgt in #423).

## What Changes

- Neuer, nur lesbarer Mobilitätskatalog mit eigener Tabelle `training.mobility_exercises` und eigenem Endpunkt `GET /api/v1/mobility-exercises` (alle Einträge, ohne Paging, nur angemeldet). Kein Sync, kein Protokoll-Bump. Der Katalog wird wie der Kraftkatalog per `HasData` aus einer eingebetteten JSON-Datei gesät und von der App lokal gecacht.
- Jeder Eintrag: stabile UUIDv5-ID (Schema aus #402), deutscher Anzeigename, englischer Originalname aus dem Datensatz (für die Suche, wie beim Kraftkatalog), deutsche Anleitung (1–4 Sätze), Art (`stretch`, `mobility`, `foamRoll`), Körperregionen, Equipment (`none` oder deutscher Equipment-Name), `perSide`, Standarddauer in Sekunden (30/30/60) und Katalogversion `2026.12.1-mobility`.
- Auswahl: 78 der 106 ausgelassenen Einträge (55 Dehnungen, 17 Mobilitätsübungen, 6 Faszienrollen). 28 Einträge (Cardio-Geräte und -Bewegungen, Plyometrie und Kondition) bleiben draußen und stehen mit Grund in `EXERCISE-CATALOG-NOTICE.md`.
- App: Segment „Kraft · Dehnen & Mobilität“ in der Übungsbibliothek mit Suche (deutsch und englisch), Filter nach Art und Region und Detail-Sheet.
- MCP: neues Lesetool `search_mobility_exercises(query?, kind?, region?)`.
- Kraftkatalog, `ExerciseAlternatives`, Volumen und Statistik bleiben unberührt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: neue Anforderung „Mobilitätskatalog“.
- `ai-connector`: „Lesende Tools“ um `search_mobility_exercises` ergänzt.

## Impact

Neu: `MobilityExercise`, `IMobilityCatalogQueries`, `MobilityCatalogQueries`, `MobilityCatalogController`, `mobility-catalog.v1.json`, Migration `AddMobilityCatalog`, App-Modell, Provider und Bibliotheks-Segment. Der OpenAPI-Vertrag erhält einen neuen Endpunkt (nicht brechend). Die Sync-Protokollversion bleibt unverändert. Der englische Name wurde auf Nutzerwunsch als Suchfeld ergänzt, nach dem Muster des Kraftkatalogs aus #402.
