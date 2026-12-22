# Proposal

## Why

Die Widgets zeigen nur festen Text. Wer wissen will, was heute ansteht und wie viel er noch essen kann, muss die App öffnen (#1150).

## What Changes

- Neues Widget „Heute“: Home-Bildschirm klein und mittel, Sperrbildschirm rund und rechteckig, mit Plan des Tages, übrigen Kalorien und Protein.
- Schalter „Werte im Widget zeigen“ unter „Mehr“, Standard an, nur auf diesem Gerät.
- Die App legt dafür einen kleinen Tagesstand mit Plan-Texten für sieben Tage in der App Group ab und entfernt ihn bei Abmeldung und Kontowechsel, auch beim Start ohne gültige Sitzung.
- Das Privacy-Manifest der Widget-Extension nennt das Lesen der App Group.

Non-Goals: Tasten im Widget, konfigurierbare Inhalte, große Widgets, Apple Watch, Kontrollzentrum, Aktualisierung über Server oder Push. Die beiden bestehenden Widgets bleiben unverändert.

Security-Auswirkungen: Plan-Text, Kalorien und Protein liegen zusätzlich in der App Group auf dem iPhone. Konto-Id, E-Mail, Token, Übungen, Gewichte und Mahlzeiten gehören nie dazu. Ist der Schalter aus, stehen dort keine Werte. Die Daten verlassen das Gerät nicht; `/datenschutz` ist nicht betroffen. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ios-app`: neue Anforderungen „Widget Heute“ und „Werte im Widget ausblenden“; „Privacy Manifest und Anzeigename“ nennt den Grund der Widget-Extension.

## Impact

`GainerWidgets.swift`, neue Datei `Shared/GainerTodaySnapshot.swift`, `NativeExtensionSnapshotStore.swift`, Pigeon-Schnittstelle, `NativeFeatureLifecycleCoordinator`, neuer `TodayWidgetPublisher`, „Mehr“ in `mobile_shell.dart`, `WidgetExtension/PrivacyInfo.xcprivacy`, Ausnahme 4 in `backend.instructions.md`. MCP: alle Werte liefern bestehende Lese-Tools; der Schalter ist eine Geräte-Einstellung.
