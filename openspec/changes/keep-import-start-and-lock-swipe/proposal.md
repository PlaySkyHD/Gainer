# Proposal: Screenshot-Import behält den Beginn und sperrt die Übernahme beim Wischen

## Why

Der Screenshot-Import (#1338) hat drei nachgestellte Ungenauigkeiten (#1368): Ein selbst gewählter Beginn springt nach erneutem Öffnen auf den Vorschlag zurück. Bei 10 Bildern zeigt nichts, dass die Bildauswahl lädt. Ein Plan, der gerade hinausgleitet, lässt sich noch übernehmen.

## What Changes

- Der Entwurf merkt sich, dass der Nutzer den Beginn gewählt hat. Ein anderes Datum ändert ihn danach auch nach erneutem Öffnen nicht.
- „Andere Bilder wählen“ zeigt das Laden selbst, wenn die Kachel „+“ bei 10 Bildern fehlt.
- Die Übernahme ist gesperrt, solange ein Plan verschoben ist, vom Beginn des Wischens bis zum Entfernen oder Zurückgleiten.

**Non-Goals:** neue Texte, neues Layout, geänderte Bewegung, Speichern oder Synchronisieren des Merkers, anderes Verhalten der übrigen Listen mit Wischen zum Löschen. Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-import`: neue Anforderungen „Gewählter Beginn bleibt im Entwurf“, „Laden der Bildauswahl sichtbar“ und „Kein weggewischter Plan in der Übernahme“.

## Impact

- App: `lib/ui/features/training_import/`, `training_import_draft.dart` und der Baustein `gainer_swipe_to_delete.dart`, der seine Verschiebung zusätzlich nach oben meldet.
- Keine Änderung an APIs, Datenmodellen des Servers, Backend, Sync oder MCP-Tools.
- Sicherheit: keine Auswirkung; der Entwurf liegt weiter nur im Speicher.
- Einordnung: private Kernjourney, Training.
