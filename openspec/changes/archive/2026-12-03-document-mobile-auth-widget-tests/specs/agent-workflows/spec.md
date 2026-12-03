## ADDED Requirements

### Requirement: Mobile-Instructions für Widget-Tests mit Anmeldung
Die Mobile-Instructions SHALL im Abschnitt „Prüfen“ verlangen, dass Widget-Tests gegen `GainerMobileApp` mit `configuration` über `authControllerFactory` einen `MobileAuthController` mit In-Memory-Datenbanken und Ersatz für `SecureSessionPlatform` einsetzen. Sie SHALL beschreiben, dass ein Test `MobileAuthController.logout()` mit einer begrenzten `tester.runAsync`-Schleife bis `MobileAuthState.signedOut` abwartet.

#### Scenario: Widget-Test gegen die echte App
- **GIVEN** ein Agent schreibt einen Widget-Test gegen `GainerMobileApp` mit `configuration`
- **WHEN** er die Mobile-Instructions liest
- **THEN** setzt er `authControllerFactory` mit `LocalDatabase(NativeDatabase.memory())`, statt in den `pumpAndSettle`-Timeout zu laufen.

#### Scenario: Abmelden im Widget-Test
- **GIVEN** ein Widget-Test löst „Abmelden“ aus
- **WHEN** er den Zustand danach prüft
- **THEN** wartet er per `tester.runAsync` und `pump()` in einer begrenzten Schleife, bis `state == MobileAuthState.signedOut`.
