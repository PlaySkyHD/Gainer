# Tasks

## 1. Datenschutzseite am Edge

- [x] 1.1 `deploy/Caddyfile`: Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“, „Wie lange Gainer Daten speichert“, „Empfänger und Drittländer“ (mit `{$GAINER_PRIVACY_TRANSFERS:[nicht konfiguriert]}`) und „Pflicht zur Angabe und automatisierte Entscheidungen“ ergänzen; Sätze zu Apple Health, OpenAI, IP-Adressen, Open Food Facts und Backups ersetzen; KI-Zustimmung in die Liste der gespeicherten Daten aufnehmen. Prüfung: CI-Edge-Smoke (Task 1.3) und `caddy validate` im Edge-Image.
- [x] 1.2 `deploy/compose.yaml` reicht `GAINER_PRIVACY_TRANSFERS` mit Default `[nicht konfiguriert]` an `edge` durch; `deploy/.env.example` dokumentiert die Variable mit Vorlage. Prüfung: `docker compose -f deploy/compose.yaml config` zeigt die Variable.
- [x] 1.3 `.github/workflows/ci.yml`, Edge-Smoke: neue Schlüsselbegriffe („Rechtsgrundlagen“, „widerrufen“), fünf Platzhalter ohne Konfiguration, Ersetzung von `GAINER_PRIVACY_TRANSFERS` im konfigurierten Lauf und Fehlen der alten Sätze prüfen. Prüfung: grüner Job im PR.

## 2. Verweis vor der Anmeldung

- [x] 2.1 `AuthScreen` zeigt unten den Verweis „Datenschutz“, der `privacyPolicyUri` über `openExternalUrl` öffnet. Prüfung: Widget-Test mit Fake-`ExternalUrlPlatform` für Anmelden und Einladung annehmen sowie ein Fehlerfall ohne Absturz.
- [x] 2.2 Erreichbarkeit bei Textgröße 2: Widget-Test scrollt zum Verweis und tippt ihn. Prüfung: `flutter test test/ui/access/auth_screen_test.dart`.
- [x] 2.3 Goldens des Anmeldebildschirms (hell, dunkel, Textgröße 2) über `goldens.yml` aktualisieren. Prüfung: Golden-Tests grün in CI.

## 3. Runbook

- [x] 3.1 `deploy/RUNBOOK.md`, Abschnitt „Externes TestFlight / Beta App Review“, Teil 4: HTTP-Status 200, kein Platzhalter auch bei `GAINER_PRIVACY_TRANSFERS`, vollständige Betreiberangaben und Checkliste je Anbieter. Prüfung: Abgleich mit dem Szenario „Platzhalter vor der Einreichung geprüft“ im Review.

## 4. Abgleich

- [x] 4.1 Jede neue Aussage der Seite gegen die Codestellen in `design.md` prüfen und `openspec validate complete-privacy-policy-art13 --strict` ausführen. Prüfung: Validierung grün, Review ohne offenen Befund.

## Workflow follow-up

- Change vor dem Merge archivieren und `openspec validate --specs --strict` ausführen.
