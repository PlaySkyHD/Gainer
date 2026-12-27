# Proposal

## Why

In #1187 las `NativeHealthActivity.readRecovery` Schlaf, Ruhepuls und HRV in einem Aufruf; der Ruhepuls war neu. Bei Bestandsnutzern ohne ergänzte Freigabe hätte ein Fehler seiner Abfrage auch Schlaf und HRV verworfen. Der Code ist seit PR #1196 in Ordnung, aber `.agents/instructions/ios.instructions.md` nennt den Fall nicht, und Dart-Tests zeigen ihn nicht, weil sie die native Schnittstelle ersetzen.

## What Changes

- `.agents/instructions/ios.instructions.md` erhält im Abschnitt „HealthKit und Live Activities“ einen Punkt: Kommt in einem Aufruf zu bisher gelesenen HealthKit-Typen ein neuer hinzu, gelten `errorAuthorizationNotDetermined` und `errorNoData` je Typ als „keine Proben“, andere Fehler werden weiter gemeldet. Vorbild ist `NativeHealthActivity.meansNoSamples`.

## Non-Goals

- Kein Swift-, Dart- oder Testcode und kein geändertes Verhalten der App.
- Keine Nachstellung am Gerät und keine automatische Prüfung der Regel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Neuer HealthKit-Typ in den iOS-Instructions“.

## Impact

- Betroffen ist nur die Agent-Konfiguration; keine APIs, Datenmodelle oder Backend-Komponenten.
- Security: keine Auswirkung. Datenschutzerklärung, Privacy Manifeste und MCP-Skills bleiben gültig, weil sich weder Daten noch Verhalten ändern.
- Keine Breaking Changes. Gehört zum Betrieb der Agent-Umgebung, nicht zu einer Phase der Kernjourney.
