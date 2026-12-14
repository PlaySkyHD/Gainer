# Tasks

## 1. Konfiguration und Instruction

- [x] 1.1 `.editorconfig`, Abschnitt `[*.cs]`: Die Zeilen CA1822, CA1859, CA1861 und CA1869 entfernen. Den Kommentar auf die MSTest-Regeln beschränken, den Migrationsabschnitt unverändert lassen. Prüfung: `git grep -n 'CA1859\|CA1869' -- .editorconfig` ist leer, und die MSTEST-Zeilen sowie `[src/Gainer.Infrastructure/Persistence/Migrations/*.cs]` stehen weiter da.
- [x] 1.2 `.agents/instructions/backend.instructions.md`, Abschnitt „Code“: Die CA-Einzelliste durch den Verweis auf `latest-recommended` ersetzen, die MSTest-Regeln nennen und den Pfad `<sdk>/Sdks/Microsoft.NET.Sdk/analyzers/build/config/` zur `analysislevel_<n>_recommended.globalconfig` angeben. Prüfung: `git grep -n 'setzt sie auf' -- .agents/instructions/backend.instructions.md` ist leer, und die Zeile nennt `latest-recommended` und den Pfad.

## 2. Nachweise

- [x] 2.1 Die Regeln in der SDK-globalconfig prüfen: In `analysislevel_10_recommended.globalconfig` des verwendeten SDK stehen CA1822, CA1859, CA1861 und CA1869 auf `warning`, und es gibt keinen Treffer für `MSTEST`.
- [x] 2.2 `dotnet build src/Gainer.Api` ist lokal grün, einschließlich `Gainer.Infrastructure` mit den Migrationen. Den Build von `Gainer.slnx` mit den Testprojekten belegt die PR-CI (Job `backend`).
- [x] 2.3 Gegenproben, nicht committet: Eine Probe in `src/Gainer.Infrastructure` mit CA1869 (`new JsonSerializerOptions(...)` direkt an `JsonSerializer.SerializeToElement`), CA1822 (Instanzmethode `Value() => 123` ohne Instanzzugriff) und CA1861 bricht den Build ab. Die Regeln kommen für `src/` und `tests/` aus derselben `Directory.Build.props`. Eine Migrationsdatei mit konstanter Spaltenliste und einer Instanzmethode ohne Instanzzugriff meldet weder CA1861 noch CA1822. Die Ausgabe kommt in den PR.
- [x] 2.4 `openspec validate editorconfig-ca-rules-via-analysislevel --strict`, `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
