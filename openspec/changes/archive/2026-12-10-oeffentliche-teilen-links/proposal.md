# Proposal

## Why

Nutzer wollen ein Training oder einen Tag Freunden, einem Trainer oder einer Gruppe zeigen. Heute geht das nur per Screenshot: ein kleiner Ausschnitt, schwer lesbar und nicht zurückholbar (Issue #824). Gainer soll einen Link erzeugen, der eine übersichtliche Nur-Lese-Seite im Browser öffnet, ohne App und ohne Konto. Der Nutzer bestimmt Inhalte und Ablauf und kann den Link jederzeit beenden.

## What Changes

- Neue Tabelle `share_links` (nicht im Sync): Eigentümer, SHA-256-Hash des Tokens, Art (`workout`, `day`), Bezug, Titel, gewählte Inhalte, Anzeigename, Momentaufnahme (`jsonb`, `schemaVersion: 1`, höchstens 256 KB), Erstell- und Ablaufzeit. Das Token (128 Bit, 22 Zeichen Base64Url) erscheint nur in der Antwort auf das Erstellen.
- REST für die App: `POST /api/v1/share-links`, `GET /api/v1/share-links`, `DELETE /api/v1/share-links/{id}` mit Policy `ShareLinkCreate` (30 je Stunde und Nutzer) und höchstens 50 aktiven Links je Konto (`409 share_link_limit_reached`).
- Öffentliche Seite `GET /s/{token}` und Vorschaubild `GET /s/og.png`, anonym mit Policy `SharePage` (60 je Minute und IP). Serverseitig gerendert aus der Momentaufnahme, strenge CSP mit Hashes, `noindex`, `no-store`, keine Anfragen an fremde Hosts, keine Kontodaten. Ungültige, abgelaufene, beendete Links und Links gesperrter Konten liefern dieselbe 404-Seite.
- Ansichten Krafttraining (Kopf mit Befunden, Kennzahlen, Körperkarte mit interaktiver Muskelliste, Satztabellen mit Vorwerten und Änderung, Volumenvergleich mit dem letzten Training desselben Plans) und Tag (Training wie oben, Kalorienkurve, Makros mit Ziel und Anteilen, Eiweiß je Mahlzeit, Mahlzeiten, Wasser, Koffein, Bewegung, Zusammensetzung des Tagesziels einschließlich Aktivitätsausgleich).
- Port der App-Regel für Vorwerte nach C# (`PreviousValues`) mit gemeinsamer Fixture `previous-values.json`; die Geometrie der Körperkarte wandert in eine reine Dart-Datei, ein Generator schreibt `src/Gainer.Api/Sharing/body-map.json`, ein Drift-Test hält beide gleich.
- MCP: `create_share_link` (Bestätigung vor dem Veröffentlichen), `list_share_links`, `revoke_share_link` (Bestätigung), Guidance und Skill `fitness-data-principles`.
- App: „Als Link teilen“ im beendeten Training, „Tag als Link teilen“ im Ernährungstag, Teilen-Sheet, Verwaltung „Geteilte Links“ unter Mehr › Daten & Sync, Pigeon `shareUrl`.
- Keine Tokens in Logs und Traces: Edge-Route `/s/*` mit `log_skip`, Routenvorlage in API-Logs und Traces, Test über Logger, OpenTelemetry-Export und `ActivityListener`.
- Löschung, Export (`shareLinks` ohne Token und Momentaufnahme), Widerruf der Gesundheits-Einwilligung und Deaktivierung entfernen bzw. berücksichtigen Links; ein Hintergrunddienst löscht Abgelaufenes stündlich.
- Regeln: Ausnahme in `security.instructions.md` und `openspec/config.yaml`; Datenschutzerklärung mit Abschnitt „Geteilte Seiten“; RUNBOOK-Hinweis für den Host-Caddy.

Non-Goals: Woche und Monat (#842), Puls und Energie im Krafttraining (#843), Cardio mit Strecke (#844), Live-Ansicht, Kommentare, Statistik zu Aufrufen, Passwortschutz, Teilen an Gainer-Konten.

Keine Breaking Changes: neue Endpunkte und ein optionales Exportfeld; kein Sync-Feld, keine Sync-Protokollerhöhung.

## Capabilities

### New Capabilities

- `sharing`: Teilen-Links (Erstellen, Liste, Beenden, Ablauf, Grenzen), öffentliche Seite mit Sicherheits-Headern, Momentaufnahme und Inhalte der Ansichten Krafttraining und Tag, Vorwerte-Port und Geometrie der Körperkarte, App-Ablauf.

### Modified Capabilities

- `account-access`: „Isolation fachlicher Daten“ nennt Teilen-Links als einzige Ausnahme; neu „Teilen-Links in Löschung, Export, Widerruf und Deaktivierung“ und „Öffentliche Teilen-Seiten als anonyme Routen“.
- `ai-connector`: neu „Teilen-Links über den Connector“ mit Bestätigung vor dem Veröffentlichen und Beenden.
- `ios-app`: neu „Geteilte Links unter Mehr“ und „Datenschutzseite nennt geteilte Seiten“.
- `operations`: neu „Edge leitet Teilen-Seiten ohne Zugriffsprotokoll weiter“.

## Impact

- **Backend:** neue Ordner `src/Gainer.Core/Sharing`, `src/Gainer.Infrastructure/Sharing`, `src/Gainer.Api/Sharing`; `PreviousValues.cs` in `Gainer.Core/Training`; Migration `AddShareLinks`; `AppDbContext`, `AccountDeletionService`, `AccountDataExportQuery`/Export-Vertrag, `HealthConsentStore` bzw. Kontodeaktivierung, `GainerApiExtensions` (Policies, Worker), MCP-Tools und Guidance, OpenAPI.
- **App:** API-Client und Repository für Teilen-Links, Teilen-Sheet, Verwaltung, Menüeinträge in `workout_menu_sheet.dart` und `nutrition_screen_cupertino.dart`, Zeile in `mobile_shell.dart`, `body_map_geometry.dart`, `tool/export_body_map.dart`, Pigeon `shareUrl` mit Swift.
- **Deploy:** `deploy/Caddyfile` (Route `/s/*` mit `log_skip`, Datenschutzerklärung), `deploy/RUNBOOK.md`.
- **Regeln:** `.agents/instructions/security.instructions.md`, `openspec/config.yaml`.
- **Sicherheit und Datenschutz:** Neuer anonymer Endpunkt mit Rate Limit je IP; Token nur als Hash gespeichert und nie geloggt; der Eigentümer kommt nur aus der Sitzung; Admins sehen keine fremden Links. Privacy Manifeste bleiben unverändert: Gesundheits- und Fitnessdaten sind für App-Funktionen deklariert, kein Tracking, keine neue Required-Reason-API (`UIActivityViewController`); das Widget teilt nichts.
