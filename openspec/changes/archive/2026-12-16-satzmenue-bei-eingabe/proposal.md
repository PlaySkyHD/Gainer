# Proposal

## Why

Im laufenden Training schließt sich das Satzmenü an der Satznummer sofort wieder, wenn ein Zahlenfeld fokussiert ist und die Liste ganz nach unten gescrollt steht, typischerweise am letzten Satz einer Übung (#1108). Das Menü nimmt dem Feld beim Öffnen den Fokus. Dadurch verschwindet die Leiste über der Tastatur, am Gerät auch die Tastatur, und die Liste wird höher und federt zurück. Flutter schließt ein Menü, dessen Vorfahren-Liste scrollt; danach kehrt der Fokus ins Feld zurück. Satzart, Notiz, Duplizieren und Entfernen sind so am letzten Satz während der Eingabe nicht erreichbar.

## What Changes

- Das Satzmenü nimmt einem fokussierten Zahlenfeld den Fokus nicht mehr weg. Solange es offen ist, bleiben Feld, Tastatur und Eingabeverbindung erhalten (Entscheidung des Besitzers: Tastatur bleibt offen).
- Wählt der Nutzer einen Menüeintrag, endet zuerst die laufende Zahleneingabe wie beim Statusfeld: Das Feld speichert seinen Text und gibt den Fokus ab, danach wirkt der Eintrag.
- Schließt der Nutzer das Menü ohne Auswahl, bleibt das Feld fokussiert.

Non-Goals: Änderungen an `GainerMenuButton` und anderen Menüs, an Flutter oder an Inhalt, Trefferfläche und VoiceOver des Satzmenüs. Security-Auswirkungen: keine. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `training-session`: neue Anforderung „Satzmenü bei laufender Eingabe“.

## Impact

- App: `apps/mobile/lib/ui/features/training/set_row.dart` (`_SetNumber`, neue Funktion `endSetFieldInput`).
- Keine APIs, Datenmodelle, Sync- oder Backend-Komponenten betroffen; kein MCP-Tool betroffen, weil sich keine erfassten Daten oder Ergebnisse ändern.
- Gehört zur privaten Kernjourney (Training erfassen).
