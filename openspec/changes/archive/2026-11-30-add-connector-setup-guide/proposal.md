# Proposal

## Why

Unter „Mehr“ → „Verbundene Apps“ fehlt eine Anleitung, wie ChatGPT oder Claude mit Gainer verbunden werden. Bisher erscheinen nur ein Satz und die MCP-Adresse, und das nur, solange keine App verbunden ist. Wer einen zweiten Assistenten hinzufügen will, findet die Adresse nicht mehr.

## What Changes

- „Verbundene Apps“ zeigt immer den Abschnitt „Assistent hinzufügen“: die kopierbare MCP-Adresse und die Zeile „KI-Assistent verbinden“, die eine Anleitung öffnet.
- Neuer Screen „Anleitung“: Adresse zum Kopieren, nummerierte Schritte für ChatGPT und Claude (Menüpfade bewusst mit Hinweis auf abweichende Bezeichnungen je Version) und Hinweise zu Lesezugriff, Passkey und Trennen.
- Der leere Zustand verweist nur noch kurz auf die Adresse darunter.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `account-access`: Anforderung „Verbundene Apps in der App“.

## Impact

Neu: `connector_guide_screen.dart` (Anleitung und gemeinsame Zeile `ConnectorUrlRow`). Geändert: `connected_apps_screen.dart`. Nur App, kein Server, kein Endpunkt, keine Daten. Der MCP-Server bleibt unverändert, weil die Anleitung keine Fitnessdaten zeigt.
