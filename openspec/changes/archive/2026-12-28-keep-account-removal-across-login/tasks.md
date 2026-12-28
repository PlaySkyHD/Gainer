# Tasks

## 1. Schlüsselbund und Port

- [x] 1.1 Dienst für Löschaufträge in `SecureSessionKeychain.swift`, Pigeon-Methoden mit Generaten, Port `PendingRemovalPlatform` mit Adapter. Prüfung: `RunnerTests.swift` (getrennt vom Checkpoint, Hinzufügen und Entfernen, ungültige UUID, Neuinstallation leert) im CI-Job „iOS Simulator XCTest“; erneutes Erzeugen der Pigeon-Dateien ohne Diff.

## 2. Anmeldung und Start

- [x] 2.1 Auftrag übersteht gescheiterte Anmeldung, Kontowechsel, Passkey und Einladung. Prüfung: `mobile_auth_controller_test.dart`, vier Wege mit gesperrtem Merker, ohne Änderung rot.
- [x] 2.2 Sind beide Orte nicht beschreibbar, bleiben Checkpoint und Einladungstoken. Prüfung: Test je Anmeldeweg, ohne Änderung rot.
- [x] 2.3 Der Start fragt für das Konto des Checkpoints zuerst den Server; ohne Verbindung bleibt es geschlossen. Prüfung: Tests „wieder bestätigtes Konto“ und „ohne Verbindung“, ohne Änderung rot.
- [x] 2.4 Ein nicht lesbarer Ort hält das Konto ohne Verbindung geschlossen; ein verworfener Checkpoint gibt den Auftrag im selben Start frei. Prüfung: Tests „wenn sein Ort nicht lesbar ist“ und „läuft im selben Start“, ohne Änderung rot.

## 3. Abschluss

- [x] 3.1 `flutter analyze`, betroffene Tests laut `scripts/affected_flutter_tests.py` und `tools/openspec/openspec.sh validate keep-account-removal-across-login --strict` ohne Befund.
