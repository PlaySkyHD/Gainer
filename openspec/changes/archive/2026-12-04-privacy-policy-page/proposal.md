# Proposal

## Why

Externe TestFlight-Tester und Apples Beta-Prüfung brauchen eine öffentlich erreichbare Datenschutzerklärung. App Review Guideline 5.1.1(i) verlangt einen Link in App Store Connect und einen leicht erreichbaren Zugang in der App. Heute beantwortet der Edge jeden Pfad außer API, Health, AASA und `/accept-invitation` mit 404, und die App hat unter „Mehr“ keinen Datenschutz-Eintrag und kann keine externe URL öffnen (Issue #632, Teil von #628).

## What Changes

- Der Edge liefert unter `/datenschutz` eine statische deutsche Datenschutzerklärung als Inline-HTML aus dem Caddyfile, ohne Script und CSS, mit den bestehenden Site-Headern und unveränderter CSP.
- Verantwortlicher, Kontakt-Mail und Hosting setzt Caddy zur Parse-Zeit aus `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL` und `GAINER_PRIVACY_HOSTING` ein; Default jeweils `[nicht konfiguriert]`. `deploy/compose.yaml` reicht sie an `edge` durch, `deploy/.env.example` dokumentiert sie leer.
- Der CI-Edge-Smoke prüft `/datenschutz` mit Default-Werten und mit gesetzten Testwerten.
- `MobileAppConfiguration` leitet `privacyPolicyUri` einmalig aus dem kanonischen API-Ursprung ab (`<origin>/datenschutz`).
- Neue Pigeon-Methode `openExternalUrl(String url)`: iOS zeigt die Seite in einem `SFSafariViewController`, nur für `https`.
- „Mehr“ erhält am Ende der Gruppenliste (vor dem Abmelden) die Gruppe „Rechtliches“ mit der Zeile „Datenschutz“.

Non-Goals: KI-Zustimmung (#634), Runbook-Texte (#636), Selbstlöschung des Kontos (#637), Impressum.

Security: Die Seite enthält keine Nutzerdaten und wiederholt nichts aus der Anfrage. Keine personenbezogenen Betreiberangaben im Repo. Die native Seite öffnet nur `https`-URLs. Kein neuer API-Endpunkt, keine neue Dependency. Kein Breaking Change.

Phase: private Kernjourney (Voraussetzung für externes TestFlight).

## Capabilities

### New Capabilities

### Modified Capabilities
- `ios-app`: Der Edge beantwortet zusätzlich `/datenschutz`; neue Anforderungen für Inhalt und Konfiguration der Datenschutzseite und für den Eintrag „Datenschutz“ unter „Mehr“.

## Impact

- Edge: `deploy/Caddyfile`, `deploy/compose.yaml`, `deploy/.env.example`, `.github/workflows/ci.yml` (Edge-Smoke).
- App: `apps/mobile/pigeons/mobile_platform_api.dart` und generierter Code, `platform_ports.dart`, neuer `PigeonExternalUrlPlatform`, `MobileAppConfiguration`, `MobileAuthController`, `mobile_shell.dart`.
- iOS: `GainerMobilePlatform.swift` (SFSafariViewController), XCTest für die `https`-Prüfung.
- Keine Backend-API, kein Datenmodell.
