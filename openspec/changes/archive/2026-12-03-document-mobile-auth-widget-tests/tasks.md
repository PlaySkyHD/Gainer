## 1. Instructions
- [x] 1.1 `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, nach dem Punkt zu `AppLifecycleListener` um `authControllerFactory` mit In-Memory-Datenbanken ergänzen.
- [x] 1.2 Im selben Abschnitt das Abwarten von `MobileAuthController.logout()` per `tester.runAsync`-Schleife beschreiben.

## 2. Validierung
- [x] 2.1 Genannte Namen und Beispieldateien gegen den Code prüfen (`authControllerFactory`, `LocalDatabase`, `NativeDatabase.memory()`, `SecureSessionPlatform`, `MobileAuthState.signedOut`, `_settleLogout`).
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills` grün.
- [x] 2.3 Change im selben PR archivieren; `openspec validate --specs --strict` danach grün.
