# Proposal

## Why

Die Datenschutzseite `/datenschutz` (#632) beschreibt ehrlich, was Gainer speichert, ihr fehlen aber Pflichtangaben eines Hinweises nach Art. 13 DSGVO (Rechtsgrundlagen, Widerruf, Speicherdauer, Empfänger mit Drittländern, Pflicht zur Angabe). Drei Sätze sagen mehr, als der Code hält (Apple Health „nicht an Dritte“, OpenAI „gehen nicht mit“, IP-Adressen). Tester sollen die Seite außerdem vor der Anmeldung lesen können. Auftrag: Issue #645 im Paket #628 (externes TestFlight).

## What Changes

- `deploy/Caddyfile`, Seite `/datenschutz`: neue Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“, „Wie lange Gainer Daten speichert“, „Empfänger und Drittländer“ und „Pflicht zur Angabe und automatisierte Entscheidungen“; korrigierte Sätze zu Apple Health, OpenAI, IP-Adressen und Open Food Facts; Backup-Absatz beschreibt die Aufbewahrungsregel ohne Höchstfrist; die Liste der gespeicherten Daten nennt den Datensatz der KI-Zustimmung (Fassung und Zeitpunkt).
- Neue Umgebungsvariable `GAINER_PRIVACY_TRANSFERS` (Default `[nicht konfiguriert]`) für die vom Betreiber geprüften Angaben je Anbieter (Vertragsgesellschaft, Länder, Grundlage der Übermittlung, Kopie der Garantien) und zu den Logs des Host-Webservers; durchgereicht in `deploy/compose.yaml`, dokumentiert mit Vorlage in `deploy/.env.example`.
- CI-Edge-Smoke (`.github/workflows/ci.yml`) prüft neue Schlüsselbegriffe, die Ersetzung der neuen Variable und das Fehlen der alten Sätze.
- App: Der Anmelde- und Einladungsbildschirm zeigt unten den Verweis „Datenschutz“, der die Datenschutzerklärung über `openExternalUrl` öffnet.
- `deploy/RUNBOOK.md`, Abschnitt „Externes TestFlight / Beta App Review“: erweiterte Prüfung vor der ersten Einreichung (HTTP 200, kein Platzhalter auch bei `GAINER_PRIVACY_TRANSFERS`, Checkliste je Anbieter, vollständige Betreiberangaben).

Kein Breaking Change. Ohne gesetzte neue Variable zeigt die Seite einen weiteren Platzhalter; die Runbook-Prüfung fängt das vor der Einreichung ab.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ios-app`: Datenschutzerklärung am Edge (vierte Betreibervariable, Pflichtangaben, korrigierte Aussagen) und Verweis auf dem Anmeldebildschirm.
- `operations`: Prüfung der Datenschutzangaben im Runbook-Abschnitt „Externes TestFlight / Beta App Review“.

## Impact

- Betroffen: `deploy/Caddyfile`, `deploy/compose.yaml`, `deploy/.env.example`, `deploy/RUNBOOK.md`, `.github/workflows/ci.yml`, `apps/mobile/lib/ui/features/access/auth_screen.dart` mit Widget-Test und Goldens.
- Keine API-, Datenmodell- oder Backend-Änderung.
- Security: Die Seite bleibt ohne Script und CSS, Header und CSP bleiben unverändert. Betreiberangaben kommen nur aus der Umgebung; das Repository enthält keine Aussage zu SCC, Data Privacy Framework oder Vertragsgesellschaften.
- Betrieb: Der Betreiber muss `GAINER_PRIVACY_TRANSFERS` auf dem Server setzen, bevor er zur Beta App Review einreicht.
- Kernjourney: gehört zur Vorbereitung des externen TestFlight (private Beta).

## Non-Goals

- Einholen einer ausdrücklichen Einwilligung für Gesundheitsdaten (#644); die Seite nennt sie als geplant und beruft sich nicht auf Art. 9 Abs. 2 lit. a.
- Technischer Löschablauf (#637); die Seite verspricht keinen.
- Art.-14-Information für eingeladene Mail-Adressen, Rechtsberatung, feste Aussagen zu SCC oder Data Privacy Framework.
