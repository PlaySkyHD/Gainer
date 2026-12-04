# Design

## Context

Die Seite `/datenschutz` ist statisches HTML in `deploy/Caddyfile` (`respond`-Heredoc), ohne Script und CSS. Betreiberangaben setzt Caddy beim Parsen aus Umgebungsvariablen ein (`{$VAR:[nicht konfiguriert]}`); `deploy/compose.yaml` reicht sie mit demselben Default an `edge` durch, weil Caddy seinen Default nur für ungesetzte, nicht für leere Variablen nutzt. Die App öffnet die Seite bisher nur nach der Anmeldung (Mehr → Datenschutz, KI-Zustimmungsdialog) über `ExternalUrlPlatform.openExternalUrl(MobileAppConfiguration.privacyPolicyUri)`.

Die neuen Aussagen stützen sich auf diese Codestellen:
- MCP liest aus Apple Health übernommene Werte: `src/Gainer.Api/Mcp/GainerBodyTools.cs` (`list_check_ins`); der Strava-Export verwirft Health-Cardio: `StravaExportProcessor.BuildAsync`.
- OpenAI erhält nur Text/Foto bzw. Übungsangaben: `OpenAiMealEstimator.cs`, `OpenAiMuscleSuggester.cs`.
- Open Food Facts erhält Suchbegriffe und Barcodes vom Server: `OpenFoodFactsCatalog.cs`.
- Gelöschte Trainings bekommen `DeletedAtUtc`: `WorkoutMutationHandler.cs`; abgelaufene Sitzungen löscht erst die nächste Anmeldung (`DeviceSessionService.cs`), Einladungen bleiben als Datensatz (`AccountInvitationService.cs`).
- Backups: `deploy/scripts/backup.sh` (`restic forget --keep-daily 7 --keep-weekly 5 --keep-monthly 12`, über `BACKUP_KEEP_*` konfigurierbar).
- KI-Zustimmung: Tabelle `ai.ai_consents` mit `Version` und `GrantedAtUtc`; der Widerruf löscht die Zeile (`src/Gainer.Core/Ai/AiConsent.cs`).
- Persönliche Ziele werden berechnet (`CalculatedTargetPlanner.cs`), daher kein Satz „kein Profiling“.

## Goals / Non-Goals

**Goals:**
- Eine einzige neue Variable `GAINER_PRIVACY_TRANSFERS` für alle vertragsabhängigen Angaben (Vertragsgesellschaft, Länder, Übermittlungsgrundlage, Kopie der Garantien, Logs des Host-Webservers).
- Fester Text nur für das, was der Code belegt.
- Verweis vor der Anmeldung ohne neue Plattform-Schnittstelle.

**Non-Goals:**
- Keine neue Seite, kein Script, kein CSS; Header und CSP bleiben.
- Keine Änderung an API, Datenmodell oder nativem Code.

## Decisions

- **Eine Freitext-Variable statt einer je Anbieter.** Die Angaben hängen von Verträgen ab, die das Repository nicht kennt; eine Variable mit Vorlage in `.env.example` hält Compose und Caddyfile schlank. Alternative: Variablen je Anbieter (OpenAI, B2, Hosting, Strava). Verworfen, weil die Zahl der Anbieter und Angaben schwankt und jeder fehlende Wert ein weiterer Platzhalter wäre.
- **Abschnitt „Drittanbieter“ wird zu „Empfänger und Drittländer“.** Er nennt zusätzlich Hosting-Anbieter und Backup-Speicher und endet mit dem Wert von `GAINER_PRIVACY_TRANSFERS`. Die bisherigen Einträge bleiben inhaltlich, nur die korrigierten Sätze ändern sich.
- **Host-Webserver.** Die Seite begrenzt „keine IP-Adressen“ und „kein Zugriffsprotokoll“ auf die Gainer-Dienste und verweist für den vorgeschalteten Webserver auf die Betreiberangaben in `GAINER_PRIVACY_TRANSFERS`. Alternative: eigene Variable für Logs. Verworfen; das Issue legt eine Variable fest.
- **Verweis in der App.** `AuthScreen` zeigt am Ende der scrollenden Liste ein `GainerTextAction` mit Chevron („Datenschutz“), zentriert in einer `Row`. Der Tipp ruft den vorhandenen Helfer `openPrivacyPolicy` (Fehler als Hinweis) mit `controller.externalUrls.openExternalUrl(controller.configuration.privacyPolicyUri)` auf. Weil der Verweis Teil der `ListView` ist, scrollt er bei großer Schrift und Tastatur mit und überdeckt nichts. Alternative: fester Fußbereich außerhalb der Liste. Verworfen, weil er bei Tastatur und Textgröße 2 Eingabefelder verdecken könnte.

## Risks / Trade-offs

- [Betreiber vergisst die neue Variable] → Seite zeigt `[nicht konfiguriert]`; die Runbook-Prüfung `grep -c 'nicht konfiguriert'` ist vor der Einreichung Pflicht.
- [Freitext enthält `<`, `>`, `{` oder `}`] → Hinweis in `.env.example` wie bei den übrigen Variablen.
- [Rechtliche Bewertung] → Wir sind keine Juristen; die Seite übernimmt nur die im Issue festgelegten Formulierungen und lässt die Grundlage für Gesundheitsdaten ausdrücklich offen (#644).

## Migration Plan

Deploy des Edge-Images mit der neuen Seite. Vor der ersten Einreichung zur Beta App Review setzt der Betreiber `GAINER_PRIVACY_TRANSFERS` in der Server-`.env` und führt die Runbook-Prüfung aus. Rückweg: vorheriges Edge-Image deployen.
