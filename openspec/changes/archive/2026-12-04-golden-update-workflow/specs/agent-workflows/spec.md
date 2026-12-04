## ADDED Requirements

### Requirement: Golden-Erzeugung ohne x86-64-Linux
Der Workflow `.github/workflows/goldens.yml` SHALL nur per `workflow_dispatch` ohne Inputs laufen, `permissions` genau `contents: read` und keine Secrets nutzen, auf `ubuntu-latest` `flutter test --update-goldens --tags golden` ausführen und genau die neuen oder sichtbar geänderten PNGs unter `apps/mobile/test/**/goldens/` als Artefakt `goldens` mit Pfaden relativ zu `apps/mobile/` hochladen; ohne Treffer SHALL er ohne Artefakt mit der Notiz „Keine neuen oder geänderten Goldens“ enden.

#### Scenario: Unveränderte Goldens
- **GIVEN** alle Goldens auf `main` passen pixelgleich zur Ausgabe
- **WHEN** `gh workflow run goldens.yml --ref main` läuft
- **THEN** endet der Lauf grün ohne Artefakt, und die Zusammenfassung nennt „Keine neuen oder geänderten Goldens“.

#### Scenario: Neues Golden auf einem Branch
- **GIVEN** ein gepushter Branch enthält einen Golden-Test ohne Referenz-PNG
- **WHEN** ein Agent `gh workflow run goldens.yml --ref <branch>` startet
- **THEN** enthält das Artefakt `goldens` genau diese PNG unter `test/.../goldens/<name>.png`.

#### Scenario: Abholweg ohne x86-64-Linux
- **GIVEN** ein Agent auf aarch64-Linux braucht ein neues Golden
- **WHEN** er `.agents/instructions/mobile.instructions.md` oder `apps/mobile/README.md` liest
- **THEN** findet er denselben Weg: Branch pushen, Workflow starten, `gh run download <run-id> -n goldens -D <leeres-verzeichnis>`, Inhalt nach `apps/mobile/` kopieren, nur die erwarteten PNGs committen; die Beschreibung des Tags `golden` in `apps/mobile/dart_test.yaml` nennt den Workflow `goldens.yml` als Alternative zu x86-64-Linux.

### Requirement: Golden-Update schreibt nur abweichende Referenzen
Im Update-Modus SHALL der Test-Comparator der Mobile-App (`ChangedOnlyGoldenComparator`, aktiviert über `apps/mobile/test/flutter_test_config.dart`) eine Referenz-PNG nur schreiben, wenn sie fehlt oder sein Vergleich scheitern würde; der Vergleich selbst SHALL unverändert bleiben. Eine Toleranz wie bei der Muskelkarte (0,01 %) SHALL für Vergleich und Schreibentscheidung gleich gelten.

#### Scenario: Pixelgleiche, byte-verschiedene Referenz
- **GIVEN** eine Referenz-PNG ist pixelgleich zur Ausgabe, aber byte-verschieden
- **WHEN** der Comparator beim Update schreibt
- **THEN** bleibt die Datei unverändert und gelangt nicht ins Artefakt.

#### Scenario: Abweichung innerhalb der Toleranz
- **GIVEN** der Comparator hat eine Toleranz von 0,01 %, und die neue Ausgabe weicht um höchstens diesen Anteil ab
- **WHEN** er beim Update schreibt
- **THEN** bleibt die Referenz unverändert; bei größerer Abweichung wird sie überschrieben.
