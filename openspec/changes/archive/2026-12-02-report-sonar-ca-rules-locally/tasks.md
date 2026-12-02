## 1. Konfiguration
- [x] 1.1 CA1859, CA1861 und CA1869 in `.editorconfig` unter `[*.cs]` auf `warning` setzen; CA1861 für EF-Migrationen ausschalten.
- [x] 1.2 Backend-Instructions, Abschnitt „Code“, um die Regeln ergänzen.

## 2. Validierung
- [x] 2.1 `dotnet build Gainer.slnx -warnaserror` und `dotnet format Gainer.slnx --verify-no-changes --no-restore` bleiben grün.
- [x] 2.2 Eine temporäre Testklasse mit `new JsonSerializerOptions(JsonSerializerDefaults.Web)` im Aufruf, einem konstanten Array-Argument und einer privaten Methode mit Rückgabetyp `IEnumerable<int>` für eine `List<int>` bricht den Build mit CA1869, CA1861 und CA1859.
- [x] 2.3 `openspec validate --specs --strict` grün; Change im selben PR archivieren.
