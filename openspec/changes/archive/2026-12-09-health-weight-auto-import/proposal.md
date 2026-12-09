# Proposal

## Why

Nach dem Wiegen mit einer Waage, die nach Apple Health schreibt, muss der Nutzer heute „Mehr → Apple Health“ öffnen und das Gewicht von Hand übernehmen. Körperfett, fettfreie Masse, Schritte und Cardio kommen dagegen beim Öffnen der App von selbst an (Issue #786).

## What Changes

- Neue Klasse `HealthWeightSync` (`apps/mobile/lib/data/repositories/health/health_weight_sync.dart`): übernimmt nach dem ersten vollständigen Pull beim Öffnen des Kontos und nach jeder Rückkehr in den Vordergrund Gewichtsmessungen der letzten 90 Tage einschließlich heute. Kalender und Körper-Tab starten beim Laden nur dann einen Lauf, wenn in dieser Vordergrundphase noch keiner Apple Health gelesen hat; sonst läse jeder Sync 90 Tage neu. Ein Lauf zur Zeit; weitere Auslöser schließen sich an. Je lokalem Tag gilt die jüngste Messung fremder Quellen; eigene Gainer-Proben werden nie übernommen. Ohne vollständigen Pull, der in der aktuellen Vordergrundphase begann, übernimmt sie nichts, damit ein noch nicht gezogener Server-Check-in nicht überschrieben wird. Ein Lauf schreibt nur in der Phase, in der er begann; Verlassen der App und Ausschalten beenden auch einen laufenden Lauf.
- `BodyRepository.autoImportHealthWeights`: liest die Check-ins einmal je Lauf und schreibt über `LocalSyncStore.commitMutation` mit dem bestehenden Proben-Ledger `health-ledger:body-mass`. Tag ohne Check-in: neuer Check-in nur mit Gewicht. Tag mit Check-in: „Eingabe behalten“ – ein gespeichertes Gewicht wird nur ersetzt, wenn es selbst ein Health-Wert des Tages ist (fremde Messung des Tages oder früher übernommene Probe laut Ledger).
- Berechtigung: Der automatische Lauf fragt nie selbst an. Er startet erst, wenn der Gewichts-Lesezugriff schon einmal nach einer Nutzeraktion angefragt wurde (Health-Dialog im Check-in, manueller Gewichtsimport, Einschalten des Schalters); ein Installationsmerker hält das fest.
- Schalter „Gewicht automatisch übernehmen“ in „Mehr → Apple Health“, standardmäßig an, gespeichert je Installation; die Fußzeile erklärt, dass übernommene Werte wie jeder Check-in mit dem Gainer-Server synchronisiert werden.
- Nach einer Übernahme laden Körper-Tab und Kalender neu.
- MCP-Hinweise (`GainerMcpGuidance.cs`, Skill `fitness-data-principles`) nennen das Gewicht unter den Werten, die beim Öffnen der App automatisch ankommen.

Non-Goals: keine Hintergrundzustellung bei geschlossener App (HKObserverQuery), kein Export, keine Änderung am manuellen Prüfbildschirm außer dem Schalter.

Security und Datenschutz: keine neue Datenkategorie und kein neuer Empfänger; Gewicht aus Apple Health wird schon heute nach Bestätigung übernommen und mit dem eigenen Gainer-Server synchronisiert. Der Nutzer wird weiter nur aus der Sitzung abgeleitet; der Lauf prüft vor jedem Commit, dass das Konto noch aktiv ist. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: neue Anforderungen „Automatische Gewichtsübernahme aus Apple Health“, „Schalter und Freigabe der Gewichtsübernahme“ und „Gewichtsübernahme erst nach vollständigem Pull“; geändert „Gewicht aus und nach Apple Health“ (Verweis auf die automatische Übernahme), „Freiwillige Health-Berechtigungen nach Nutzeraktion“ (Gewicht als automatisch übermittelter Wert) und „Gewichtsimport mit Prüfung und Duplikatschutz“ (Bestätigungspflicht gilt im Prüfbildschirm, gemeinsames Ledger).

## Impact

Mobile-App: `BodyRepository`, `CheckInHealthCoordinator`, `HealthReviewCoordinator`, neue `HealthWeightSync`, `MobileAuthController`/`AccountScope`, `SyncRepository` (Abfrage, ob ein Sync einem laufenden beiträte), `BodyViewModel`, `CalendarScreen`, `MobileShell`, `HealthReviewScreen`. Backend: nur Hinweistexte des MCP-Servers. Keine API-, Datenbank- oder Sync-Formatänderung; Privacy Manifest und Datenschutzerklärung bleiben gültig (gleiche Datenkategorie, gleicher Empfänger).
