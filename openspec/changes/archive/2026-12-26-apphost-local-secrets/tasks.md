# Tasks

## 1. AppHost

- [x] 1.1 Test in `AppHostTopologyTests`: Der AppHost trägt eine `UserSecretsId`. Vor dem Fix rot. Prüfung: `dotnet test` für diese Klasse.
- [x] 1.2 `UserSecretsId` und Launch-Profil ergänzen. Prüfung: Test aus 1.1 grün; `dotnet user-secrets set` endet mit Exit 0; der AppHost startet zweimal nacheinander mit laufender API und gesetzter `OpenFoodFacts__ContactEmail`.
- [x] 1.3 Publish unverändert. Prüfung: `aspire publish` mit und ohne Änderung, `diff -r` ohne Unterschied.

## 2. Dokumentation

- [x] 2.1 README nennt das Vorgehen bei einem älteren Volume. Prüfung: `git grep -n 'gainer-postgres-data' -- README.md`.
