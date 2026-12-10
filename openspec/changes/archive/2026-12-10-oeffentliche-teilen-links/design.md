# Design

Quelle der fachlichen Entscheidungen ist Issue #824 (Abschnitte „Entscheidungen“ und „Design“, App-Entwurf vom Nutzer am 2026-12-10 bestätigt). Dieses Dokument hält die technischen Entscheidungen der Umsetzung fest.

## Kontext

- Gainer kennt bisher nur Daten des angemeldeten Nutzers. Teilen-Links sind die erste bewusste Veröffentlichung eigener Daten an Menschen ohne Konto.
- Muster im Bestand: Einladungstoken (`AccountInvitationService`: Zufall per `RandomNumberGenerator`, Speicherung als SHA-256), serverseitige Seite mit CSP-Hash (`ConnectorConsentPage`), Tabelle außerhalb des Syncs mit Aufräumdienst (`FeedbackEntry`, `FeedbackCleanupWorker`), Rate-Limit-Policies (`PerClientWindow`, Datenexport je Nutzer), Routenvorlage statt Pfad in Logs und Traces (`CorrelationIdMiddleware`, `RequestRouteTemplate`).

## Entscheidungen

### Datenmodell

`ShareLink : UserOwnedEntity` in `Gainer.Core/Sharing` mit `Id`, `TokenHash` (32 Byte, eindeutig), `Kind` (`workout`/`day` als Text), `WorkoutId?`, `LocalDate?`, `Title` (≤ 120), `IncludeNotes`, `IncludeBodyWeight`, `IncludeMeals`, `DisplayName?` (≤ 40), `Snapshot` (`jsonb`, ≤ 256 KB), `CreatedAtUtc`, `ExpiresAtUtc?`. Prüfbedingungen in Postgres für Art, Bezug passend zur Art, Längen und Ablauf nach Erstellung. Der globale Nutzerfilter isoliert Liste und Beenden; nur der öffentliche Lookup per Hash ignoriert ihn bewusst und prüft danach Ablauf und Kontostatus.

Verworfen: Snapshot als Datei oder in einer zweiten Tabelle (kein Nutzen bei ≤ 256 KB), Token im Fragment wie bei Einladungen (bricht Messenger-Vorschau und Seite ohne Skript, Entscheidung im Issue).

### Token

`RandomNumberGenerator.GetBytes(16)` → `WebEncoders.Base64UrlEncode` (22 Zeichen). Gespeichert wird `SHA256.HashData(UTF8(token))`. Der öffentliche Lookup prüft zuerst das Format (`^[A-Za-z0-9_-]{22}$`), dann den Hash. Das Token steht nur in der 201-Antwort bzw. der MCP-Antwort nach Bestätigung.

### Momentaufnahme (`schemaVersion: 1`)

Die Momentaufnahme ist ein JSON-Dokument mit genau dem, was die Seite zeigt; ausgeblendete Inhalte fehlen darin. Sie enthält berechnete Werte (Volumen, 1RM, Stufen, Bestwerte, Vorwerte), damit spätere Änderungen an Daten oder Rechenregeln die Seite nicht verändern. Formatierung (Zahlen, Datum, Texte wie „+2,5 kg“) geschieht beim Rendern. Zeiten sind lokale Zeiten in `Europe/Berlin` (`LocalDays.Default`, wie MCP).

- `kind`, `createdAtUtc`, `include` (`notes`, `bodyWeight`, `meals`), `workouts` (Liste; bei `workout` genau eine), `day` (nur bei `day`).
- Training: Titel, lokale Start- und Endzeit, Dauer, Arbeits- und Aufwärmsätze, Volumen (ohne Übungen mit Körpergewichtsanteil, wenn Körpergewicht ausgeblendet), neue Bestwerte, Muskeln (Schlüssel, Sätze, Stufe, beteiligte Übungen mit Sätzen und Rolle), Übungen (Name, Körpergewichtsanteil, optional Notiz, Sätze mit Typ, kg, Wdh., RIR, 1RM ca., Vorwert, Bestwert-Markierung, optional Notiz), Vergleich (Volumen je Übung im letzten gleichen Training und heute) und optional die Trainingsnotiz.
- Tag: Datum, Tagesart, Ziel (kcal und Makros, Ausgleich), Summen, Kurvenpunkte (Uhrzeit, kcal; mit Mahlzeiten zusätzlich die Mahlzeit), Mahlzeiten (nur mit Mahlzeiten), Eiweiß je Mahlzeit mit Richtwert (nur mit Mahlzeiten und Körpergewicht), Wasser, Koffein (Einträge nur mit Mahlzeiten), Schritte und aktive Energie, Gewicht und Zusammensetzung des Ziels (nur mit Körpergewicht), Cardio-Kurzzeilen, Trainings des Tages wie oben.

Die Momentaufnahme entsteht in `Gainer.Api/Sharing/ShareSnapshotBuilder`. Für Ernährung, Wasser, Koffein, Ziele, Check-ins und Cardio ruft er dieselben Abfragen bzw. MCP-Tool-Klassen wie der Assistent (`get_nutrition_days`, `get_water`, `get_caffeine`, `get_nutrition_targets`, `list_check_ins`, `list_cardio_sessions`), damit Seite, App und Assistent gleich rechnen. Das Training lädt `IShareTrainingSource` (Infrastruktur) samt Verlauf für Vorwerte und Vergleich; die reine Abbildung liegt in `Gainer.Core/Sharing/ShareWorkoutSnapshots`, die Bestwerte kommen aus `IWorkoutSummaryQueries`. Der Builder ist der einzige Schreiber; Renderer und Tests lesen das Schema.

Grenzen: Ein Training ist beendet und nicht gelöscht, sonst `404`. Ein Tag „ohne Daten“ (kein Training, kein Ernährungseintrag, kein Wasser, keine Aktivität) ist `404`. Wird die Momentaufnahme größer als 256 KB, scheitert das Erstellen mit `400 share_link_too_large`.

### Vorwerte (`PreviousValues`)

`Gainer.Core/Training/PreviousValues.cs` portiert `previousValuesFor` aus `previous_values.dart` 1:1: Kandidaten sind nicht gelöschte Trainings mit früherem Start, neueste zuerst; Quelle `workout` nimmt zuerst das Quelltraining, `plan` das neueste Training desselben Plans, sonst das neueste mit der Übung; das n-te Vorkommen einer Übung trifft den n-ten geeigneten Block; geeignet ist ein Block mit erfasstem Satz (Kraft: Wiederholungen > 0); Zuordnung je Position innerhalb des Satztyps. Gemeinsame Fixture `contracts/fixtures/previous-values.json`, je ein Test in Dart und C#.

### Körperkarte

`_BodyMapGeometry` wandert als reine Dart-Datei nach `apps/mobile/lib/domain/models/training/body_map_geometry.dart` und liefert je Muskel und Ansicht Pfaddaten als Punktfolgen; `body_map.dart` baut daraus seine `Path`-Objekte, die Goldens bleiben unverändert. `tool/export_body_map.dart` schreibt `src/Gainer.Api/Sharing/body-map.json` (Raster 200 × 430 je Ansicht, Silhouette, SVG-Pfade mit Catmull-Rom als kubische Bézier-Kurven und Ovale als Bögen). Ein Dart-Test vergleicht die Ausgabe mit der eingecheckten Datei und nennt bei Abweichung den Befehl zum Neuerzeugen. Die API bettet die Datei als Ressource ein.

### Seite

- `SharePageController` (anonym, `[ApiExplorerSettings(IgnoreApi = true)]`, Policy `SharePage`) mit `GET /s/{token}` und `GET /s/og.png`. Antworten unter `/s/` tragen `Content-Security-Policy: default-src 'none'; style-src 'sha256-…'; script-src 'sha256-…'; img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`, `X-Robots-Tag: noindex, nofollow, noarchive`, `Cache-Control: no-store` (Bild: `public, max-age=86400`), `Referrer-Policy: no-referrer`.
- `SharePage` rendert mit Raw-String-Vorlagen und `HtmlEncoder.Default`, ein `const Style` und ein `const Script` (< 4 KB), beide per SHA-256 in der CSP. Grafiken (Körperkarte, Kalorienkurve, Balken) sind serverseitig erzeugtes SVG. Ohne Skript stehen alle Werte als Text in Listen und Tabellen.
- 404- und 429-Seiten sind byte-gleiche feste Dokumente; der Rate Limiter schreibt für Pfade unter `/s/` die 429-Seite statt ProblemDetails.
- Vorschaubild `og.png` (1200 × 630) ist ein eingebettetes festes Bild ohne persönliche Daten. Absolute Adressen (`og:image`, MCP) kommen aus `ConnectorEndpoints.Origin`, nie aus dem Host-Header.

### API und Grenzen

- `ShareLinksController` unter `/api/v1/share-links`, App-Token (Connector-Token gelten nur für MCP), Gesundheits-Einwilligung durch den bestehenden Wächter. Policy `ShareLinkCreate`: 30 pro Stunde je Nutzer (Muster Datenexport). Fehler als ProblemDetails mit `code`: `share_link_invalid` (400), `share_link_too_large` (400), `share_link_not_found` (404), `share_link_day_empty` (404, Tag ohne Inhalt; eigener Code, damit die App den Grund nennt statt einen neuen Versuch nahezulegen), `share_link_limit_reached` (409), `rate_limited` (429).
- Obergrenze 50 aktive Links je Konto, serialisiert mit `pg_advisory_xact_lock` je Nutzer wie beim Feedback, damit parallele Anfragen sie nicht gemeinsam überschreiten.
- Beenden löscht die Zeile. `ShareLinkCleanupWorker` löscht stündlich abgelaufene Zeilen aller Konten.
- Kontolöschung (`AccountDeletionService`), Widerruf der Gesundheits-Einwilligung und Deaktivierung durch einen Admin oder eine Löschanfrage löschen alle Links des Kontos in derselben Transaktion; zusätzlich liefert der Lookup nur Links aktiver Konten.

### Keine Tokens in Logs und Traces

- Edge: `handle /s/*` mit `log_skip` vor den übrigen Routen. Der Edge schreibt heute kein Zugriffsprotokoll; `log_skip` hält das für `/s/*` auch fest, falls eines dazukommt. RUNBOOK: Host-Caddy braucht für `/s/*` ebenfalls `log_skip`, wenn er protokolliert.
- API: Die Route heißt `/s/{token}`; Logs und Traces tragen nur die Vorlage (`CorrelationIdMiddleware`, AspNetCore-Instrumentierung). Der Controller loggt nichts mit dem Token. Ein Integrationstest ruft gültig, ungültig und über dem Rate Limit auf und prüft Logger-Einträge samt Scopes, den OpenTelemetry-Log-Export und Span-Namen und Tags.

### MCP

`GainerShareTools`: `create_share_link` (Schreib-Tool, `Destructive = false`, `OpenWorld = true`, Bestätigung über `ConnectorConfirmations` mit Vorschau „öffentlich für alle mit dem Link“; erst mit Token entsteht der Link), `list_share_links` (lesend, ohne Adresse), `revoke_share_link` (`Destructive = true`, Bestätigung). Schreib-Tools fehlen ohne Schreibrecht. Guidance und `fitness-data-principles` nennen die Tools; übrige Skills enthalten keine Aussagen zum Teilen (geprüft mit `git grep -n -i 'teilen\|share\|öffentlich' -- src/Gainer.Api/Mcp`).

### App

- `ShareLinkRepository` über den bestehenden `ApiClient` (nicht im Sync, nur online). Fehlercodes werden zu Zuständen des Sheets (offline, Obergrenze, zu viele Anfragen, noch nicht beim Server).
- Teilen-Sheet (`showGainerSheet`) mit Schaltern, Segmenten für den Ablauf, Anzeigename und Hinweisen; nach dem Erstellen Link mit „Teilen …“ (Pigeon `shareUrl`, `UIActivityViewController`), „Kopieren“ (`copyWithFeedback`) und „Seite ansehen“ (`openExternalUrl`).
- Verwaltung „Geteilte Links“ unter Mehr › Daten & Sync mit Liste, Wischen zum Beenden, Detail-Sheet und Bestätigungsdialog.
- Die App kennt ihre Server-Adresse (`MobileAppConfiguration.canonicalApiOrigin`) und setzt den Link aus Ursprung und `path` zusammen.

## Entscheidungen der Umsetzung

- **Wasser ohne Ziel:** Das Wasserziel ist eine Geräte-Einstellung ohne Sync (`NutritionPreferences`, Ausnahme 4 in `backend.instructions.md`). Der Server kennt es nicht; die Seite zeigt die Wassermenge des Tages ohne Ziel, ohne Einträge „keine Angabe“.
- **Eigene HTML-Kodierung:** `SharePage` kodiert `& < > " '` selbst. `HtmlEncoder.Default` kodiert auch `+` und andere Zeichen als Entitäten; Texte wie „+2,5 kg“ wären im Quelltext nicht mehr lesbar und Tests auf den Seitentext schwer. Alle Werte stehen in Text oder in Attributen mit doppelten Anführungszeichen.
- **`create_share_link` ohne Wiederholungsschutz:** Das Bestätigungstoken ist wie bei anderen Tools fünf Minuten gültig und nicht einmalig. Wiederholt ein Assistent den bestätigten Aufruf, entsteht ein zweiter Link; die erste Adresse hat der Nutzer dann meist nie gesehen. Der verwaiste Link steht in Liste und App und lässt sich beenden. `ConnectorWriteDeduplicator` würde die Adresse ein zweites Mal ausliefern und hält sie zwei Minuten im Speicher; das wiegt schwerer als ein beendbarer Zusatzlink.
- **Header am Edge:** Unter `/s/*` entfernt der Edge die Kopien von `X-Content-Type-Options`, `X-Frame-Options` und `Referrer-Policy` aus der API-Antwort, weil er sie selbst setzt; die CSP der API bleibt, die Standard-CSP des Edge greift nur ohne eigene.

## Risiken und Gegenmaßnahmen

- **Token-Leck über Logs:** Edge `log_skip`, Routenvorlage, Test. Der Token steht nie in Fehlermeldungen.
- **Erraten:** 128 Bit Zufall, Rate Limit 60/min je IP, gleiche 404-Seite für alle ungültigen Fälle.
- **Zu große Seiten:** Snapshot ≤ 256 KB; Tage mit vielen Einträgen bleiben deutlich darunter.
- **Datenschutz:** Ausnahme in `security.instructions.md` und `openspec/config.yaml`; Datenschutzerklärung nennt Zweck, Empfänger, Dauer, Rechtsgrundlage und Widerruf.

## Migration

Neue Tabelle `share_links` mit Fremdschlüssel auf den Nutzer und Kaskade; keine Änderung bestehender Tabellen, kein Backfill. Kein Sync-Feld und keine Protokollerhöhung.
