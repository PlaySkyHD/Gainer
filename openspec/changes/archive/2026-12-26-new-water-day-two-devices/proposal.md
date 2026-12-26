# Proposal

## Why

Legen zwei Geräte desselben Kontos offline denselben Wassertag an, endet das zweite Gerät mit einem Konflikt, den der Nutzer nicht verursacht hat, und eine der beiden Mengen geht beim Lösen verloren (#1197). Für neue Tage mit Health-Werten und Körpermaßen führt die App beide Stände schon zusammen.

## What Changes

- Zieht die App einen Wassertag, den sie selbst offline neu angelegt hat, addiert sie die eigenen Zugaben zur Servermenge, höchstens bis 10.000 ml.
- Hat der Nutzer die Menge offline gesetzt, gilt die gesetzte Menge.
- Beides gilt auch, wenn das erste Gerät den Tag mehrmals geschrieben hat, bis der Server die eigene Änderung bestätigt.
- In allen Fällen entsteht kein Konflikt mehr.

Non-Goals: Wassertage mit gezogener Basis (führt die App schon zusammen), Tage unter anderer ID (Tagesübernahme), Server, Protokoll, andere Ressourcen. Keine Breaking Changes. Security: Es werden nur Stände des angemeldeten Kontos zusammengeführt; Datenkategorien und Empfänger bleiben gleich. Zuordnung: private Kernjourney (Ernährung).

## Capabilities

### New Capabilities

### Modified Capabilities
- `offline-sync`: Ein neuer Wassertag hat eine leere Basis; neue Anforderung zu Zugaben, gesetzter Menge, Obergrenze und mehreren fremden Ständen.
- `meal-tracking`: Das Szenario „Zwei Geräte, derselbe Tag“ endet mit der Summe statt mit einem Konflikt.

## Impact

- App: `foreign_change_merge.dart`, `local_conflict_recovery.dart`, `day_adoption.dart` unter `apps/mobile/lib/data/repositories/sync/`, `water_intake_repository.dart` unter `nutrition/`
- HTTP-API, Datenmodell, Backend und Sync-Protokoll bleiben gleich.
