# Proposal: Sounds und Haptik im Jahresrückblick

## Why

„Dein 2026“ lebt von Bewegung, läuft aber stumm. Auflösung und Abschluss wirken dadurch flach (#1361).

## What Changes

- Vier kurze Sounds mit passender Haptik: Kartenwechsel, Auflösen der Schätzfrage, Übung des Jahres, Abschluss.
- Ein Ton-Knopf neben ×, der sich die Wahl auf dem Gerät merkt.
- Der Stummschalter schaltet den Ton aus, Musik anderer Apps läuft unverändert weiter.

**Non-Goals:** Hintergrundmusik, Video, Ton auf dem geteilten Bild, Lautstärkeregler, Schalter für Haptik, Töne auf den übrigen Karten. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `year-review`: neue Anforderungen „Sounds und Haptik der Karten“, „Ton-Knopf“ und „Wiedergabe neben anderem Ton“.
- `app-design`: neue Anforderung „Haptik im Jahresrückblick“.

## Impact

- `apps/mobile`: Rückblick, `YearReviewSource`, `GainerHaptics`, Pigeon-Schnittstelle, neuer nativer Player, fünf WAV-Dateien. Kein Backend.
- MCP: Darstellung und Geräteeinstellung; die bestehende Ausnahme für den Jahresrückblick gilt.
- Sicherheit und Datenschutz: keine neuen Daten, Empfänger oder Required-Reason-APIs.
- Einordnung: private Kernjourney.
