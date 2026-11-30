# Proposal

## Why

Der Kcal-Bedarfsrechner (#410) soll Ziele speichern, die erkennbar aus einer Berechnung stammen und ihre Herleitung behalten. Bisher lehnen Server, Sync und App jede Zielphase ab, die nicht manuell eingegeben ist. Dieses Teil-Issue (#412) schafft nur das Datenmodell; Rechner und Rechner-UI folgen in #414, #416 und #417.

## What Changes

- Neue Herkunft „Calculated“ für Zielphasen neben „Manual“ (C#: `NutritionTargetOrigin.Calculated = 2`, App: `'Calculated'`).
- Regeln je Herkunft: Manuelle Phasen haben keine Rechner-Version, Begründung, Körperziel-ID und Herleitung. Berechnete Phasen brauchen Rechner-Version (höchstens 80 Zeichen), Begründung (höchstens 500 Zeichen) und eine Herleitung als JSON-Objekt (höchstens 8 KB als kompaktes UTF-8-JSON); die Körperziel-ID ist optional.
- Neue Felder `BodyGoalId` (ohne Fremdschlüssel) und `Derivation` (`jsonb`) an jeder Zielversion; Migration `AddCalculatedNutritionTargets` mit Check-Constraints je Herkunft.
- Die neuen Felder sind unveränderlich wie die übrigen; das Beenden einer berechneten Vorgängerin vergleicht die Herleitung inhaltlich.
- API-Antwort und Sync liefern `bodyGoalId` und `derivation` additiv. Kein Protokoll-Bump, weil nur Felder an einer bestehenden Ressource hinzukommen.
- App: Modell, Codec (neue Felder nur, wenn gesetzt), `saveCalculatedTargets` im Repository; `saveTargets` macht eine heute bearbeitete berechnete Phase wieder manuell. Die Zielanzeige zeigt „Berechnet“ mit Begründung, der Editor einen Hinweis.
- MCP: `get_nutrition_targets` liefert Herkunft, Rechner-Version, Begründung, Körperziel-ID und Herleitung; `set_nutrition_targets` speichert weiterhin nur manuelle Ziele.
- Berechnete Ziele entstehen nur durch eine ausdrückliche Nutzeraktion; der Server setzt nie von selbst Ziele.

## Capabilities

### Modified Capabilities

- `nutrition-targets`: geändert „Nutzerisolation und keine automatischen Zielwerte“, „Unveränderliche Historie auf dem Server“, „Serverseitige Prüfung und Nutzerisolation“.
- `ai-connector`: geändert „Lesende Tools“ (neues Szenario für berechnete Ziele).

## Impact

- Backend: `NutritionTargets.cs`, `NutritionLimits.cs`, `AppDbContext`, neue Migration, `NutritionTargetScheduleMutationHandler`, `SmartNutritionSnapshots`, `SyncMutationExecutor`, `NutritionContracts`/`NutritionController`, OpenAPI, MCP-Tool und Skill.
- App: `nutrition.dart`, `sync_payload_codec.dart`, `nutrition_repository.dart`, Zielanzeige und Ziel-Editor.
- Eine App ohne diese Änderung kennt `derivation` nicht. Bearbeitet oder beendet sie eine berechnete Phase, sendet sie die Phase ohne Herleitung, und der Server lehnt die Änderung als ungültig ab (siehe Design).
