# Proposal

## Why

Seit #1191 lässt sich die Taille in Gainer eintragen. Wer sie auch in Apple Health führt, trägt sie zweimal ein (#1217). Gewicht, Körperfett und fettfreie Masse gleicht Gainer schon ab. Von Gainers Körpermaßen kennt Apple Health nur die Taille.

## What Changes

- Gainer übernimmt neue Taillenmessungen anderer Quellen nach dem ersten vollständigen Pull jeder Vordergrundphase. Eine Eingabe bleibt. Ein eigener Schalter unter „Mehr → Apple Health“ ist standardmäßig an.
- Eine in der App gesicherte Taille geht nach Apple Health, eine Korrektur ersetzt sie.
- Steht Gainers Wert in Apple Health, fragt das Löschen, ob er dort auch gelöscht werden soll. Die Auswahl lässt sich merken und unter „Mehr → Apple Health“ ändern.
- Datenschutzseite, `Info.plist` und MCP-Texte nennen den Abgleich.

Non-Goals: andere Maße, Vorschlag im Formular, manueller Import älterer Messungen, Löschen von Gewicht, Körperfett oder Schlaf in Apple Health.

Security und Datenschutz: Lesen und Schreiben nur nach der gemeinsamen Health-Anfrage. Messungs-UUIDs bleiben im lokalen Ledger und gehen nicht an den Server. Gelöscht werden nur Proben mit Gainers Kennung. Privacy Manifeste und Einwilligung bleiben unverändert: Gesundheitsdaten und Körpermaße sind dort schon genannt, Zweck und Empfänger bleiben gleich. Keine Breaking Changes; Backend, Sync-Vertrag und `nativeSyncProtocolVersion` bleiben.

## Capabilities

### New Capabilities

### Modified Capabilities
- `body-tracking`: neue Anforderungen für Schreiben, Übernahme, Schalter und Löschen der Taille; „Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage“ nennt die Taille.
- `ios-app`: „Datenschutzseite nennt Körpermaße“ nennt die Übernahme der Taille aus Apple Health.

## Impact

App: `lib/data/repositories/health/` (gemeinsame Basisklasse, `HealthWaistSync`, `WaistHealthCoordinator`), `BodyMeasurementRepository`, `FixedDayRepository`, `local_sync_store.dart`, `mobile_auth_controller.dart`, Körpermaße, „Mehr → Apple Health“, Kalender, Pigeon samt Generaten, `GainerHealthTypes.swift`, `NativeHealthKit.swift`, `GainerMobilePlatform.swift`, `Info.plist`. Server: nur Texte in `deploy/Caddyfile` und `src/Gainer.Api/Mcp`.
