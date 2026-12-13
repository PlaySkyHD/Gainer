# Design

## Context

`scripts/check_dart_cognitive_complexity.py` bestimmt geänderte Dart-Dateien bereits robust: `git()` mit Timeout, `resolve_commit()` über stdin (`cat-file --batch-check`), Merge-Basis, `diff --name-only -z` und ungetrackte Dateien. Die lokale Testauswahl folgt der Regel in `mobile.instructions.md`: Ordner aller Nutzer eines geänderten Bausteins, `lib/ui/core` wirkt auf alle Screens, `test/ui/training` läuft länger als 10 Minuten.

## Goals / Non-Goals

**Goals:** Eine deterministische Auswahl, die die bisherige Regel abbildet, schnell ohne `pub get` läuft und einen kopierfertigen Befehl liefert.

**Non-Goals:** Transitive Hülle über alle Importebenen (träfe bei Kernmodellen fast alle Tests), Analyzer-basierte Auflösung, Änderungen an CI oder `test_shard.py`.

## Decisions

- **Geänderte Dateien** wie das Vorbild, aber `--no-renames --diff-filter=ACMRTD` unter `apps/mobile/lib` und `apps/mobile/test`: Eine Umbenennung erscheint als alter und neuer Pfad, eine gelöschte Datei bleibt Ausgangspunkt. Der Ref wird über stdin aufgelöst (Sonar S8705).
- **Importgraph per Regex** über `import`/`export`/`part`-Direktiven aller `.dart`-Dateien unter `apps/mobile/lib` und `apps/mobile/test` am Arbeitsbaum. Alle URIs einer Direktive zählen (auch bedingte Importe). `package:gainer_mobile/…` wird auf `apps/mobile/lib/…` abgebildet, relative URIs relativ zur Datei; andere Pakete und `dart:` werden ignoriert. `part` zählt wie ein Import der Bibliothek; ein geänderter `part` macht seine Bibliothek ebenfalls zum Ausgangspunkt.
- **Eine Ebene:** Ausgangspunkte = geänderte Dateien (plus Bibliotheken geänderter Parts). Nutzer = Dateien, die einen Ausgangspunkt importieren (in `lib` oder `test`, also auch Testhelfer). Betroffen sind `*_test.dart`, die selbst Ausgangspunkt oder Nutzer sind oder einen Ausgangspunkt oder Nutzer importieren.
- **`lib/ui/core`:** Ist ein Ausgangspunkt dort, kommen `test/ui`, `test/mobile_shell_test.dart` und `test/data/services/mobile_auth_controller_test.dart` hinzu.
- **`flutter_test_config.dart`:** Es wirkt implizit auf alle Tests seines Ordners. Ist es geändert oder importiert es einen Ausgangspunkt (etwa einen Golden-Comparator unter `test/`), kommt sein Ordner hinzu.
- **Verdichtung:** Treffer unter `test/ui/training` und direkt unter `test/` als einzelne Datei, alle übrigen als Elternordner. Ein Pfad unter einem bereits ausgegebenen Ordner entfällt. Gelöschte Testdateien entfallen.
- **Lange Läufe:** Enthält ein ausgegebener Ordner `test/ui/training` (also `test`, `test/ui` oder `test/ui/training`), steht vor dem Befehl die Zeile „mit run_in_background starten (> 10 min)“.
- **Befehl:** `TZ=Europe/Berlin flutter test --reporter failures-only <pfade>` (Zeitzone des CI-Jobs `flutter-tests`). Außerhalb von x86-64-Linux (`platform.system() != "Linux"` oder `platform.machine()` nicht `x86_64`/`AMD64`) zusätzlich `--exclude-tags golden`.
- **Exit-Codes:** 0 mit Treffern oder „keine Dart-Tests betroffen“; 2 bei Git-Fehler oder unbekannter Basis.
- **Testbarkeit:** `main(argv, root=ROOT, platform_info=…)` wie das Vorbild; die Tests bauen ein temporäres Git-Repo.

## Risks / Trade-offs

- Regex statt Analyzer kann exotische Direktiven übersehen (etwa URIs aus String-Interpolation, die Dart ohnehin nicht erlaubt) → in der Praxis keine; die CI prüft die volle Suite.
- Eine Ebene kann tiefere Nutzer verfehlen → bewusst wie die bisherige Regel; die CI bleibt die vollständige Prüfung.
