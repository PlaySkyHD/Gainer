# Proposal

## Why

Das Review der Fortschrittsfotos (#1216, PR #1223) ließ sechs kleinere Fehler offen (#1222): VoiceOver verschweigt an der Kachel eine beschädigte Datei, „Alle Fotos löschen“ bricht beim ersten Fehler ab, die leere Kachel eines künftigen Tages speichert für diesen Tag, der Vergleich wird nach gescheitertem Laden leer, die Datenschutzseite lässt das gesperrte Konto aus und spricht zu weit von allen gespeicherten Daten. In der Ernährung sperrt ein abgebrochenes Foto weitere Aufnahmen, bis iOS antwortet, und wird danach noch gesendet.

## What Changes

- Die Kachel sagt VoiceOver „nicht lesbar“.
- „Alle Fotos löschen“ macht nach einem Fehler weiter, ohne eine ältere Fassung zurückzulassen.
- Hinzufügen wählt für einen künftigen Tag heute vor.
- Der Vergleich nennt ein gescheitertes Laden und bietet „Erneut laden“ an.
- Schließt der Nutzer ein Ernährungs-Formular während einer Aufnahme, gibt die App sie auf und sendet das Foto nicht.
- Die Datenschutzseite beschreibt das gesperrte Konto und begrenzt Hosting und Backups auf die Serverdaten.

Non-Goals: nativer Code, Löschauftrag nach doppeltem Fehler (#1318), Speicherort der Fotos. Security: weniger Übertragung an die KI, keine neuen Rechte oder Empfänger. Keine Breaking Changes; Backend, Sync und MCP nicht betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `body-tracking`: Hinzufügen, Seite, Vergleich; neue Anforderung „Alle Fortschrittsfotos löschen“.
- `meal-tracking`: neue Anforderung „Aufnahme endet mit dem Formular“.
- `ios-app`: Datenschutzseite zu Fortschrittsfotos und Serverdaten.

## Impact

`progress_photo_store.dart`, `lib/ui/features/body/photos/`, `nutrition_view_model.dart`, `nutrition_screen_cupertino.dart`, `nutrition_saved_foods.dart`, `deploy/Caddyfile` und die zugehörigen Tests.
