# Proposal

## Why

Haupt- und Hilfsmuskeln einer Übung anzupassen ist umständlich: Zwei getrennte Auswahl-Sheets mit „Fertig“, gesperrte Einträge in der jeweils anderen Liste, und die Körperkarte schaltet nach anderen Regeln als die Listen. Außerdem führt der Basiskatalog bei „Butterfly (Maschine)“ die vordere Schulter als Hilfsmuskel, obwohl die Maschine sie kaum beansprucht.

## What Changes

- Der Übungseditor zeigt unter der Körperkarte alle 18 Muskeln als Chips nach Gruppen. Ein Tipp schaltet keiner → primär → sekundär → keiner, ohne Sheet. Primär ist gefüllt, sekundär umrandet, beide tragen zusätzlich „Primär“ bzw. „Sekundär“ als Text.
- Karte und Chips nutzen denselben Zyklus (`MuscleSelection.cycle`) und bleiben synchron. Die Zeilen „Primär“ und „Sekundär“ fassen die Auswahl nur noch zusammen.
- Höchstzahlen bleiben 3 primär und 6 sekundär, abzüglich unbekannter Schlüssel. Ist die nächste Rolle voll, springt der Muskel zur übernächsten, und ein Hinweis unter den Chips nennt den Grund.
- Das Auswahl-Sheet `muscle_picker_sheet.dart` entfällt.
- Basiskatalog: „Butterfly (Maschine)“ hat nur noch Brust als primären Muskel und keine sekundären. Die Katalogversion steigt auf `2026.11.1`; die Migration `CorrectButterflyMuscles` aktualisiert die gesetzte Zeile und die Katalogversion aller Basiszeilen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: „Muskeln einer Übung“ (Bedienung im Editor) und „Deutscher Basiskatalog“ (Korrektur Butterfly).

## Impact

App: neu `lib/domain/models/training/muscle_roles.dart` und `lib/ui/features/training/muscle_role_editor.dart`, geändert `exercise_editor_screen.dart`, entfernt `muscle_picker_sheet.dart`. Backend: `exercise-catalog.v2.json`, Migration `20261128191412_CorrectButterflyMuscles`. Kein neuer Endpunkt, keine Änderung am Sync-Protokoll, am OpenAPI-Vertrag oder am MCP-Server; `get_muscle_volume` liest die korrigierten Katalogwerte nach der Migration.
