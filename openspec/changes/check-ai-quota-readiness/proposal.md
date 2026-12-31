# Proposal

## Why

`/health/ready` meldet eine Instanz als bereit, obwohl die Grenzen für den Screenshot-Import oder den Muskelvorschlag ungültig konfiguriert sind (#1369). Der Fehler fällt erst beim ersten Aufruf der Funktion auf, also beim Nutzer statt beim Deploy.

## What Changes

- Ein neuer Readiness-Check `ai-quota-configuration` prüft Tages- und Gleichzeitigkeitsgrenze von `TrainingImport` und `MuscleSuggestion`. Ein ungültiger Wert macht die Instanz „nicht bereit“, die Meldung nennt den Abschnitt.
- Die Grenzen (1 bis 1.000 je Tag, 1 bis 32 gleichzeitig) stehen für alle drei KI-Kontingente an einer Stelle.
- `deploy/RUNBOOK.md` nennt die beiden Grenzen im Punkt zu `/health/ready`.

Non-Goals: Prüfung der Websuche-Domains im Health-Check, andere Optionen, neue Umgebungsvariablen in `deploy/compose.yaml`, geänderte Vorgabewerte.

Kein Breaking Change bei gültiger Konfiguration.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `operations`: neue Anforderung „Readiness prüft Grenzen der KI-Kontingente“.

## Impact

- Backend: `src/Gainer.Infrastructure` (Ai, HealthChecks, Training, Nutrition). Keine Änderung an APIs, Datenmodell oder App.
- Security: Die Meldung enthält keine konfigurierten Werte, keine Secrets und keine Nutzerdaten.
- Betrieb: `deploy/scripts/deploy-release.sh` fragt `/health/ready` vor dem Umschalten ab; ein Tippfehler bricht den Deploy ab.
- Einordnung: Betrieb der privaten Beta.
