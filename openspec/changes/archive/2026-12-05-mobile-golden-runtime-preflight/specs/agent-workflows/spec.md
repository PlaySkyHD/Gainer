## MODIFIED Requirements

### Requirement: Referenzplattform der Mobile-Goldens
Tag `golden` in `apps/mobile/dart_test.yaml`, `.agents/instructions/mobile.instructions.md` („Prüfen“) und `apps/mobile/README.md` („Golden tests“) SHALL gleichlautend x86-64-Linux als Referenzplattform nennen, für macOS und ARM-Linux `--exclude-tags golden` vorgeben, `--update-goldens` nur auf x86-64-Linux erlauben und vor `goldens.yml` je neuer oder geänderter Golden-Testdatei einen lokalen Lauf `flutter test --tags golden <datei>` verlangen.

#### Scenario: Lokaler Test auf ARM-Linux
- **GIVEN** ein Agent testet `apps/mobile/test/ui/nutrition` auf einem aarch64-Linux-Rechner
- **WHEN** er der Regel folgt und `flutter test --exclude-tags golden test/ui/nutrition` ausführt
- **THEN** scheitert kein Golden an Plattformabweichungen, und die Goldens bleiben der CI überlassen.

#### Scenario: Goldens auf anderer Plattform neu erzeugen
- **GIVEN** ein Agent ändert auf macOS oder ARM-Linux bewusst eine Darstellung mit Golden-Test
- **WHEN** er die Regel liest
- **THEN** erzeugt er die Referenz-PNGs dort nicht neu, sondern überlässt das x86-64-Linux.

#### Scenario: Laufzeitfehler im lokalen Smoke-Lauf
- **GIVEN** ein Agent auf aarch64-Linux hat einen neuen Golden-Test geschrieben, dessen Finder `Bad state: No element` wirft
- **WHEN** er vor `gh workflow run goldens.yml` `flutter test --tags golden <datei>` ausführt und den gesamten Output liest
- **THEN** behebt er den Laufzeitfehler vor dem Push, statt ihn als Pixelabweichung abzutun.

#### Scenario: Nur Bildabweichung im lokalen Smoke-Lauf
- **GIVEN** der lokale Smoke-Lauf auf macOS oder ARM-Linux scheitert nur am Bildvergleich oder an der noch fehlenden neuen Referenz-PNG
- **WHEN** der Agent den Output geprüft hat
- **THEN** startet er `goldens.yml` beziehungsweise überlässt den Vergleich der CI auf x86-64-Linux und schreibt lokal keine Referenz.

## ADDED Requirements

### Requirement: Lazy-Listenzeilen in Widget-Tests zuerst bauen
Die Mobile-Instructions SHALL im Abschnitt „Prüfen“ verlangen, dass ein Test eine Zeile einer Lazy-Liste vor Prüfung, Tipp oder Golden-Aufnahme mit `scrollUntilVisible` (bei mehreren Scrollables mit vertikalem `scrollable:`-Finder) ins Bild scrollt und mit `findsOneWidget` belegt, weil `ensureVisible` allein noch nicht gebaute Zeilen nicht findet. Der Absatz zur mittigen Ausrichtung unter der schwebenden Tab-Leiste SHALL danach unverändert gelten.

#### Scenario: Golden einer noch nicht gebauten Zeile
- **GIVEN** ein Golden-Test soll bei Textgröße 2,0 einen Link zeigen, den die ListView außerhalb des Bildes noch nicht gebaut hat
- **WHEN** der Agent die Mobile-Instructions befolgt
- **THEN** ruft er zuerst `scrollUntilVisible` auf, prüft `findsOneWidget` und nimmt erst dann das Golden auf, sodass kein `Bad state: No element` entsteht.

#### Scenario: Gebaute Zeile unter der Tab-Leiste antippen
- **GIVEN** eine Listenzeile im Tab „Mehr“ ist mit `scrollUntilVisible` gebaut, liegt aber unter der `GainerFloatingTabBar`
- **WHEN** der Agent sie antippen will
- **THEN** richtet er sie nach dem Bauen gemäß dem folgenden Absatz mittig aus, pumpt und tippt erst danach.
