# Design

## Kontext

`code-review/SKILL.md` Schritt 4 und 6 sind der Vertrag für den Brief. Bisher setzt jeder Aufrufer den Brief neu zusammen; die `paths:`-Zuordnung ist Handarbeit. Die Folgerunden in PR #735 und #737 zeigen, dass dabei der vollständige Diff und das Lesen aller Dateien am aktuellen Head verloren gehen.

## Entscheidungen

- **Ein Skript, kein Template.** Eine Vorlage in `references/` ließe die `paths:`-Zuordnung bei Handarbeit. Das Skript gibt nur Pfade und feste Sätze aus, keine Regelinhalte; die Regeln bleiben in den Instructions. Die Pflichtliste in Schritt 4 bleibt als Vertrag stehen.
- **Aufruf:** `--base`, `--head`, `--level medium|low|high` sind Pflicht, `--issue <n>` und `--prior <datei>` optional. Revisionen werden wie `resolve_commit` über `git cat-file --batch-check` aus stdin aufgelöst; danach erscheinen nur geprüfte SHAs in der argv (S8705). `--prior` wird mit derselben Pfadregel und Meldung wie `safe_path` aus #734 nur unterhalb von Arbeits- oder Temp-Verzeichnis gelesen (S8707).
- **Wurzel:** Das Skript arbeitet im Repository des Arbeitsverzeichnisses (`git rev-parse --show-toplevel`) und liest die Instructions und Einstiegsdateien aus dessen Arbeitsbaum, also dort, wo auch der Reviewer liest.
- **Frontmatter ohne YAML-Bibliothek:** Ausgewertet wird der Block zwischen den ersten beiden `---`; unter `paths:` zählen Listeneinträge `- "glob"` mit oder ohne Anführungszeichen bis zum nächsten Schlüssel. Instructions ohne `paths:` (`code-review`, `security`) sind immer Pflicht, weil Claude sie in jede Sitzung lädt.
- **Globs:** `glob_regex` aus `tests/skills/test_sonar_backend_paths.py` wird ins Skript kopiert (`**/` → `(?:.*/)?`, `**` → `.*`, `*` → `[^/]*`), weil `fnmatch` mit `*` auch `/` trifft und ein Test kein Importziel ist. Der Sonar-Test bleibt unverändert.
- **Lesen am Head (Evidenz aus PR #737):** Der feste Diff-Satz allein genügte nicht. Der Brief verlangt zusätzlich, jede Datei der Dateiliste am Head zu lesen, auch wenn sie seit einer Vorrunde unverändert ist, und das Berichtsformat verlangt je Datei „gelesen am Head `<sha>`“. Das setzt die bestehende Regel „Belege verschiedener Heads nicht zusammensetzen“ um; die im Kommentar genannte Alternative, Abdeckung aus der Vorrunde zu übernehmen, würde die Regel ändern und ist nicht Teil dieses Changes.
- **Gelöschte Dateien:** Am Head gelöschte Dateien bleiben in der Dateiliste, mit dem Vermerk „am Head gelöscht, nur im Diff prüfen“, weil sie dort nicht lesbar sind.
- **Level:** medium höchstens 5, low höchstens 3 Befunde in der Zusammenfassung, high ohne eigene Grenze; der Brief betont, dass die Grenze nur die Zusammenfassung betrifft.
- **Fehler:** Exit 1 mit Meldung auf stderr bei unbekannter Revision, verbotenem `--prior`-Pfad oder Git-Fehler; dann keine Ausgabe auf stdout.

## Risiken

- Neue Instructions mit ungewöhnlicher Frontmatter (etwa `paths:` als Inline-Liste) würden nicht erkannt. Alle heutigen Instructions nutzen Blocklisten; der Test prüft die Zuordnung gegen die echten Dateien.
