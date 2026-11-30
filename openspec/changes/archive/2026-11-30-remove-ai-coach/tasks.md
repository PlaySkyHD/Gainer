# Tasks

## 1. Backend

- [x] 1.1 OpenAI-Anbieter und `DailyRequestQuota` nach `Gainer.Core.Ai` bzw. `Gainer.Infrastructure.Ai` verschieben und alle Nutzer umstellen.
- [x] 1.2 Coach-Dienst, Coach-Gedächtnis, Kontingent, Optionen, Controller, Verträge, Rate-Limit-Policy, Health-Check und Konfigurationsabschnitt entfernen.
- [x] 1.3 Kontoexport ohne `coachMemories`; MCP-Tool `list_coach_notes`, Server-Anweisung und Skill-Hinweise entfernen.
- [x] 1.4 Migration `RemoveCoachMemory` erzeugen und formatieren.
- [x] 1.5 Tests anpassen: Coach-Tests löschen, gemeinsame OpenAI-Tests auf den neuen Namespace umstellen, Export- und Connector-Tests ohne Coach.
- [x] 1.6 OpenAPI-Vertrag neu erzeugen und die Brüche in `accepted-breaking-changes.json` eintragen.

## 2. App

- [x] 2.1 Coach-Feature, Repository, API-Modelle und -Aufrufe sowie den Eintrag in der Shell entfernen.
- [x] 2.2 Tests und Integrations-Fixture anpassen, betroffene Goldens neu erzeugen.

## 3. Doku

- [x] 3.1 README, Runbook, Paritätsdokument und Agent-Skill ohne Coach.

## 4. Prüfung

- [x] 4.1 `dotnet build`, `dotnet format --verify-no-changes`, Backend-Tests grün.
- [x] 4.2 `flutter analyze`, `dart format`, betroffene Flutter-Tests grün.
- [x] 4.3 `openspec validate remove-ai-coach --strict`, archivieren, `openspec validate --specs --strict`.
