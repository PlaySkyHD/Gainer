# Proposal

## Why

Mehrere Agents haben unabhängig dasselbe SwiftPM-Paket in Docker (`swift:6.1`) nachgebaut, um die Foundation-only-Dateien der Watch aus `apps/mobile/ios/Shared/` samt Tests unter Linux zu typprüfen (#821, #832, drei Review-Runden). `ios.instructions.md` sagt bisher nur „Typen und Build belegt erst die CI“, und der CI-Job „iOS Simulator XCTest“ läuft rund 15 Minuten. Ein festes Skript spart diese Umwege (Issue #902).

## What Changes

- Neues Skript `scripts/check_shared_swift.sh`: baut die gelisteten Foundation-only-Dateien aus `apps/mobile/ios/Shared/` und ihre Tests als SwiftPM-Paket in Docker (`swift:6.1`) und führt `swift test` aus. Exit 0 grün, 1 Kompilier- oder Testfehler, 2 Werkzeugfehler oder Listenabweichung.
- Die Listen sind fest; das Skript prüft vor Docker die Imports und meldet nicht gelistete Foundation-only-Dateien.
- `.agents/instructions/ios.instructions.md`, Abschnitt „Prüfen“: nennt das Skript; „Typen und Build belegt erst die CI“ gilt nur noch für den übrigen Code.
- Kein neuer CI-Job; „iOS Simulator XCTest“ bleibt verbindlich.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Linux-Prüfung des geteilten Watch-Swift-Codes“.
- `ios-app`: Anforderung „Prüfung und Auslieferung“, letzter Satz präzisiert (lokale Prüfung des Foundation-only-Codes).

## Impact

- Neue Datei `scripts/check_shared_swift.sh`, Test `tests/skills/test_check_shared_swift.py` (Import- und Werkzeugprüfung ohne Docker).
- `.agents/instructions/ios.instructions.md`.
- Keine API, kein Datenmodell, kein Backend, keine App-Änderung. Keine Swift-Quelle und kein CI-Workflow ändert sich.
- Security: keine Nutzerdaten; Docker-Lauf mit read-only Mount, `--rm`. Keine Breaking Changes.
- Non-Goals: Tests gegen Pigeon-Typen (`MobilePlatformApi.g.swift`) unter Linux, Linux-Build weiterer Targets, Digest-Pin des Images.
- Phase: Entwicklungswerkzeug, keine Produktjourney.
