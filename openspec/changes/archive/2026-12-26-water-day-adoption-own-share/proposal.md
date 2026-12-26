# Proposal

## Why

Setzt der Nutzer auf dem Telefon offline die Wassermenge eines neuen Tages, während der Assistent denselben Tag unter einer anderen ID mehrmals ändert, rechnet die App die gesetzte Menge still als Zugabe. Auch Zugaben gehen an der Obergrenze teilweise verloren. Die Tagesmenge ist danach falsch, ohne Konflikt oder Hinweis (#1300).

## What Changes

- Übernimmt die App einen fremden Wassertag unter anderer ID, behält sie den eigenen Anteil (Zugaben seit der Anlage oder gesetzte Menge), bis der Server die eigene Änderung bestätigt.
- Jeder weitere fremde Stand wird bis dahin mit diesem Anteil zusammengeführt: Eine gesetzte Menge gilt, Zugaben kommen zum letzten fremden Stand hinzu, höchstens bis 10.000 ml.
- Setzt der Nutzer nach der Übernahme ausdrücklich die angezeigte Menge, gilt sie als gesetzt.

Non-Goals: andere Tagesressourcen, Server, Protokoll, Oberfläche, Korrektur von Tagen, die vor dem App-Update schon übernommen waren. Keine Breaking Changes. Security: Es werden nur Stände des angemeldeten Kontos zusammengeführt; Datenkategorien und Empfänger bleiben gleich. Zuordnung: private Kernjourney (Ernährung).

## Capabilities

### New Capabilities

### Modified Capabilities
- `offline-sync`: Die Anforderung „Neuer Wassertag auf zwei Geräten“ gilt ausdrücklich für jeden weiteren fremden Stand bis zur Bestätigung, auch unter anderer ID.

## Impact

- App: `adoptLocalDay` und Doc-Kommentare zu `WaterOwnShare` in `apps/mobile/lib/data/repositories/sync/day_adoption.dart`
- HTTP-API, Datenmodell, Backend und Sync-Protokoll bleiben gleich.
