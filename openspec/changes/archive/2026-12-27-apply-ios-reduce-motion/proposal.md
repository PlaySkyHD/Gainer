# Proposal

## Why

Die iOS-Einstellung „Bewegung reduzieren“ wirkt in der App nicht (#1228). Flutter meldet sie auf iOS nur als `AccessibilityFeatures.reduceMotion`; die App fragt überall `MediaQuery.disableAnimations` ab, das dort `false` bleibt. Nur die Übungszeichnungen lesen den richtigen Wert (#1190).

## What Changes

- `app.dart` leitet `MediaQuery.disableAnimations` für die ganze App auch aus `reduceMotion` ab, ab dem ersten Bild und beim Umschalten in der offenen App.
- Neuer Baustein `GainerAnimatedSize` ersetzt `AnimatedSize` an acht Stellen: Bei reduzierter Bewegung gilt die neue Größe im selben Bild. `AnimatedSize` mit Dauer 0 wirft in Debug-Builds und Tests einen Layoutfehler.
- `lints.dart` meldet `AnimatedSize` außerhalb des Bausteins.
- Die Übungszeichnung liest nur noch `MediaQuery`; der Pfeil neben dem Monatsnamen im Kalender springt bei reduzierter Bewegung.

Non-Goals: neue Regeln, welche Bewegung reduziert wird; Seitenübergänge des Frameworks; Apple Watch, Widget und Live Activity. Keine Breaking Changes. Security: keine Daten, Endpunkte oder Berechtigungen betroffen. Zuordnung: Fehlerbehebung der bestehenden App (MVP).

## Capabilities

### New Capabilities

### Modified Capabilities
- `ios-app`: neue Anforderung „Bewegung reduzieren aus iOS“.
- `agent-workflows`: neue Anforderung „AnimatedSize nur über GainerAnimatedSize“.

## Impact

- `apps/mobile/lib/ui/core/app.dart`, `lib/ui/core/components/`, sieben weitere Dateien unter `lib/ui/features/`
- `tools/dart-complexity/lints.dart`, `.agents/instructions/mobile.instructions.md`
- API, Sync, Datenbank und MCP sind nicht betroffen.
