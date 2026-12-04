# Design

## Context

Siehe proposal.md. Das Design stammt aus Issue #634 (Entscheidung des Produktinhabers vom 2026-12-04). Die drei KI-Endpunkte liegen in `NutritionController` (`meal-estimates`, `label-scans`) und `MuscleSuggestionsController`; Kontingent und Provider sitzen in den Infrastruktur-Adaptern `OpenAiMealEstimator`, `OpenAiNutritionLabelScanner` und `OpenAiMuscleSuggester`. MCP ruft OpenAI nie auf. Die App hält kontobezogene Dienste im `AccountScope`, der beim Abmelden oder Kontowechsel verworfen wird. #632 lieferte `privacyPolicyUri`, `openExternalUrl`, die Zeile „Datenschutz“ und die Seite im Caddyfile.

## Goals / Non-Goals

**Goals:**
- Serverseitige Durchsetzung vor jedem Provider- und Kontingentzugriff, unabhängig vom Client.
- Eine gemeinsame App-Funktion für alle fünf Aktionen und genau eine Wiederholung nach `403`.

**Non-Goals:**
- Lokale dauerhafte Kopie der Zustimmung, Sync-Protokolländerung, MCP-Tool.

## Decisions

- **Eigene Tabelle `ai.ai_consents` statt Feld im Sync-Profil.** Entity `AiConsent : UserOwnedEntity` mit `UserId` als Primärschlüssel (FK auf den Nutzer, Cascade), `Version int` und `GrantedAtUtc`. Die Zustimmung wirkt sofort und online; ein Feld im versionierten `UserProfile` hinge an der Outbox und bräuchte einen Sync-Protokollwechsel. Der Name folgt der Konvention der übrigen Tabellen (Schema + snake_case) statt `AiConsents` aus dem Issue. Eine fehlende Zeile heißt „nicht erteilt“, Widerruf löscht die Zeile.
- **Version im Core.** `AiConsentPolicy.CurrentVersion = 1` und `IsCurrent(int?)` liegen in `Gainer.Core.Ai`; ältere Versionen gelten als nicht erteilt.
- **Upsert per `INSERT … ON CONFLICT`.** Zwei gleichzeitige `PUT` eines Kontos dürfen nicht an der Primärschlüssel-Verletzung scheitern; die `UserId` kommt aus `IUserContext`. Widerruf über `ExecuteDeleteAsync` mit Query-Filter und explizitem Nutzer.
- **Durchsetzung als Resource-Filter `[RequireAiConsent]`.** Er läuft nach Authentifizierung und Autorisierung, aber vor Model Binding und Action. So liest der Server bei fehlender Zustimmung weder das Multipart-Formular noch ein Bild, und Kontingent und Provider bleiben unberührt. Alternative „Prüfung in jedem Adapter“ verworfen: dreifacher Code, und die Bildprüfung im Controller liefe vorher.
- **Endpunkte im `AiConsentController`** unter `api/v1/account/ai-consent` mit `[Authorize]`, Antwort `AiConsentResponse(granted, version, grantedAt, currentVersion)`. Die drei KI-Aktionen deklarieren zusätzlich `403` im OpenAPI-Vertrag; das ist laut `Test-OpenApiCompatibility.ps1` kein Bruch.
- **App: `AiConsentRepository` im `AccountScope`.** Status im Speicher (`ValueNotifier`), Laden, Erteilen, Widerrufen und Verwerfen über `ApiClient`. Er hält auch den Öffner der Datenschutzerklärung, damit Dialog und Unterseite dieselbe Aktion nutzen. `NutritionViewModel` und `TrainingLogRepository` erhalten ihn optional; ohne ihn (Tests ohne Konto) entfällt die App-Abfrage, der Server prüft trotzdem.
- **Gemeinsame UI-Funktion `ensureAiConsent(context, consent)`** in `lib/ui/core/privacy/`: bekannter Status → weiter; sonst laden, Dialog zeigen; „Datenschutzerklärung“ öffnet die URL und zeigt den Dialog erneut. Ladefehler zeigen „Online erforderlich“.
- **Wiederholung nach `403`.** Das ViewModel erhält pro Aktion einen Rückruf `renewConsent`; bei `ai_consent_required` verwirft es den Status, ruft den Rückruf (Dialog) auf und wiederholt nur den Upload genau einmal, ohne das Foto neu aufzunehmen. „Abbrechen“ endet still. Das Muskel-Sheet macht dasselbe in `_ask` und schließt sich nach „Abbrechen“.
- **Unterseite „Datenschutz“** als eigener Screen nach dem Muster der Strava-Seite: Zeile „Datenschutzerklärung“, Gruppe „KI-Auswertung“ mit Schalter, Aktivitätsindikator beim Laden, deaktiviert mit „Online erforderlich“ offline oder bei Ladefehlern.

## Risks / Trade-offs

- [Alte App-Versionen erhalten `403`] → für TestFlight hingenommen; die Fehlermeldung der App fällt auf den allgemeinen Text zurück.
- [Status im Speicher veraltet nach Widerruf auf anderem Gerät] → Server prüft immer; die App reagiert auf `403` mit Dialog und einer Wiederholung.
- [Gespeicherte Zustimmung fehlt in der Aufzählung der gespeicherten Daten auf `/datenschutz`] → Die Seite wird in #645 nach Art. 13 überarbeitet; hier nur der verlangte Satz.

## Migration Plan

EF-Migration `AddAiConsents` legt `ai.ai_consents` an. Nach dem Deploy haben alle Konten keine Zustimmung; die App fragt beim ersten Gebrauch. Rückbau: Migration zurücknehmen; die Endpunkte verschwinden mit dem Code.
