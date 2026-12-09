# Design

## Kontext

Issue #800 legt Entscheidungen, Datenmodell und UI fest (Entwurf vom Nutzer am 2026-12-09 bestätigt). Dieses Design hält die daraus abgeleiteten Verträge fest, auf die sich Backend und App verlassen.

## Datenmodell

Entität `FeedbackEntry : UserOwnedEntity` (`Gainer.Core.Feedback`), Tabelle `tracking.feedback`:

| Spalte | Typ | Regel |
| --- | --- | --- |
| `Id` | uuid | vom Server |
| `UserId` | uuid | FK `AppUser`, `ON DELETE CASCADE` |
| `Category` | text | `Bug`, `Wish`, `Question` (Check-Constraint) |
| `Area` | text null | höchstens 100 Zeichen |
| `Text` | text | 1–2000 Zeichen nach Trim (UTF-16-Einheiten; App-Zähler, Eingabegrenze und Diktat zählen genauso) |
| `Source` | text | `App`, `Mcp` |
| `Client` | text null | höchstens 100 Zeichen |
| `Status` | text | `New`, `Seen`, `Adopted`, `Discarded` |
| `CreatedAtUtc`, `StatusChangedAtUtc` | timestamp | |

Indizes `(Status, CreatedAtUtc)` und `(UserId, CreatedAtUtc)`. Zeilenumbrüche im Text bleiben erhalten (anders als beim Gedächtnis); getrimmt werden nur Anfang und Ende, Steuerzeichen außer `\n` und `\t` werden entfernt. Bereich und Client werden getrimmt; leere Werte werden `null`.

## Senden

`IFeedbackService.SubmitAsync(FeedbackSubmission)` mit Kategorie, Bereich, Text, Quelle und Client. Der Nutzer kommt aus `IUserContext`. Der Dienst nimmt per Nutzer eine Advisory-Sperre (wie `UserMemoryStore`), zählt Einträge mit `CreatedAtUtc > jetzt − 24 h` und wirft bei ≥ 10 `FeedbackException` mit Code `feedback_rate_limited`; ungültige Werte ergeben `feedback_invalid`. Die Sperre verhindert, dass parallele Aufrufe das Limit überschreiten.

## HTTP-Verträge

Alle unter `api/v1`, JSON in camelCase, Enum-Werte klein geschrieben.

- `POST /api/v1/feedback` (App-Token, Gesundheits-Einwilligung nicht ausgenommen): Body `{ "category": "bug"|"wish"|"question", "area": string?, "text": string, "client": string? }` → `201` mit `{ "id": uuid }`. `400` ProblemDetails mit `code=feedback_invalid`, `429` mit `code=feedback_rate_limited`. Connector-Tokens erhalten `401`/`403` wie bei anderen App-Endpunkten.
- `GET /api/v1/account-operator/feedback?status=new|seen|done` → `{ "newCount": int, "items": [ { "id", "category", "area", "source": "app"|"mcp", "client", "createdAt", "status": "new"|"seen"|"adopted"|"discarded", "email", "preview" } ] }`, neueste zuerst; `preview` sind die ersten 200 Zeichen. Ohne `status` gilt `new`; unbekannter Wert `400`.
- `GET /api/v1/account-operator/feedback/{id}` → Detail mit `text` und `statusChangedAt`; setzt `new` auf `seen` (die Antwort zeigt bereits `seen`). Unbekannte Id `404`.
- `POST /api/v1/account-operator/feedback/{id}/status` mit `{ "status": "adopted"|"discarded" }` → `204`; aus `adopted`/`discarded` `409` mit `code=feedback_status_final`; unbekannte Id `404`.

Die Admin-Endpunkte nutzen die vorhandene Policy `AccountOperatorAuthorization` (Rolle pro Request aus der DB, nur App-Token) und `[AllowWithoutHealthConsent]` wie die übrige Kontoverwaltung. Der Admin-Dienst `IFeedbackReviewService` liest mit `IgnoreQueryFilters()` und verbindet nur die E-Mail aus `AppUser`. Statusänderungen laufen über `ExecuteUpdateAsync` mit Bedingung auf den Ausgangsstatus, damit der Ownership-Interceptor fremde Zeilen nicht als Verstoß wertet und gleichzeitige Änderungen nicht doppelt greifen.

## MCP

Neue Klasse `GainerFeedbackTools` mit `submit_feedback(category, text, area?, confirmationToken?)`, `ReadOnly=false`, `Destructive=false`. Die Filter in `GainerConnectorExtensions` erlauben Tools aus einer Liste `WithoutWritePermission` (nur `submit_feedback`) auch ohne Schreibrecht. Die Operation für `ConnectorConfirmations.Check` ist `category|area|text` (normalisiert); die Frage zeigt Art, Bereich und den vollen Text. Nach Bestätigung läuft das Speichern über `ConnectorWriteDeduplicator.RunOnceAsync` (Schlüssel aus denselben Werten). Der Client ist der Name der verbundenen App aus der Connector-Session (`ConnectorClientRegistry`/Device-Session der Anfrage); fehlt er, `null`. Rate-Limit-Fehler ergeben eine `McpException` mit „Heute schon 10 Rückmeldungen gesendet, bitte morgen erneut.“ Das Tool schreibt keine Sync-Daten und nutzt deshalb nicht `IConnectorWriter`.

## Löschung

`FeedbackCleanupWorker` (Muster `AccountSignalCleanupWorker`) ruft `IFeedbackRetention.RemoveExpiredAsync`: `ExecuteDeleteAsync` mit `IgnoreQueryFilters()` für `Adopted`/`Discarded` mit `StatusChangedAtUtc < jetzt − 30 Tage` sowie jeden Status mit `CreatedAtUtc < jetzt − 180 Tage`. `AccountDeletionService` bekommt `Owned<FeedbackEntry>()`. Der Export bekommt `feedback` mit Kategorie, Bereich, Quelle, Text, Status und Eingang, älteste zuerst; `AccountExport.SchemaVersion` wird 2.

## App

- App-Version: neue Pigeon-Methode `appVersion()` → `"<CFBundleShortVersionString> (<CFBundleVersion>)"`.
- Diktat: `MealDictationController` wird zu einem allgemeinen `DictationController` (gleiche Logik, neutrale Benennung); `meal_dictation_controller.dart` nutzt ihn weiter, die bestehenden Tests bleiben unverändert grün.
- Formular `FeedbackScreen` unter `ui/features/feedback/`, Repository `FeedbackRepository` mit `submit` (Fehler als Ergebnis: offline, rate-limited, invalid, server).
- Admin: `FeedbackReviewRepository`, Liste und Detail unter `ui/features/access/` neben der Kontoverwaltung; reine Funktionen `findUnitValues(text)` und `buildGitHubIssueUrl(...)` mit Unit-Tests.
- Das Badge „kg/kcal“ der Liste prüft die Vorschau (erste 200 Zeichen), weil die Liste nur sie erhält; das Detail markiert den vollen Text.
- GitHub-URL: `https://github.com/PlaySkyHD/Gainer/issues/new?title=…&body=…&labels=…`; Titel „[Feedback] “ + erste 60 Zeichen; Body mit Kategorie, Bereich, Quelle/Client, Text und „Aus Gainer-Feedback übernommen“; Label `bug`/`enhancement`/`question`; über 8000 Zeichen kodiert wird der Text gekürzt und mit „…(gekürzt)“ markiert. Nach dem Öffnen setzt die App `adopted`.

## Verworfene Alternativen

- Backend legt GitHub-Issues an: braucht ein Token und umgeht die Sichtung; vom Nutzer ausgeschlossen.
- ASP.NET-Rate-Limit-Policy: greift nicht pro MCP-Tool, weil MCP einen einzigen Endpunkt hat; daher Zählung in der DB.
