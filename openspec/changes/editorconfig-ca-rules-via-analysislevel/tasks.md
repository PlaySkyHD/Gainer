# Tasks

## 1. Konfiguration und Instruction

- [x] 1.1 `.editorconfig`, Abschnitt `[*.cs]`: Die Zeilen CA1822, CA1859, CA1861 und CA1869 entfernen. Den Kommentar auf die MSTest-Regeln beschränken, den Migrationsabschnitt unverändert lassen. Prüfung: `git grep -n 'CA1859\|CA1869' -- .editorconfig` ist leer, und die MSTEST-Zeilen sowie `[src/Gainer.Infrastructure/Persistence/Migrations/*.cs]` stehen weiter da.
- [x] 1.2 `.agents/instructions/backend.instructions.md`, Abschnitt „Code“: Die CA-Einzelliste durch den Verweis auf `latest-recommended` ersetzen, die MSTest-Regeln nennen und den Pfad `<sdk>/Sdks/Microsoft.NET.Sdk/analyzers/build/config/` zur `analysislevel_<n>_recommended.globalconfig` angeben. Prüfung: `git grep -n 'setzt sie auf' -- .agents/instructions/backend.instructions.md` ist leer, und die Zeile nennt `latest-recommended` und den Pfad.

## 2. Nachweise

- [x] 2.1 Die Regeln in der SDK-globalconfig prüfen: In `analysislevel_10_recommended.globalconfig` des verwendeten SDK stehen CA1822, CA1859, CA1861 und CA1869 auf `warning`, und es gibt keinen Treffer für `MSTEST`.
- [x] 2.2 `dotnet build` der Projekte unter `src/` ist grün, einschließlich `Gainer.Infrastructure` mit den Migrationen.
- [x] 2.3 Gegenproben, nicht committet: CA1869 in einem Testprojekt und CA1822 (`internal int Value() => 123;`) unter `src/` brechen den Build ab. Eine Migrationsdatei mit konstanter Spaltenliste und einer Instanzmethode ohne Instanzzugriff meldet weder CA1861 noch CA1822. Die Ausgabe kommt in den PR.
- [x] 2.4 `openspec validate editorconfig-ca-rules-via-analysislevel --strict`, `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
