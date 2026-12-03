## Why

In PR #552 liefen Widget-Tests gegen das echte `GainerMobileApp` zuerst in „pumpAndSettle timed out“, weil `MobileAuthController.initialize` die echte lokale Datenbank unter der Fake-Uhr von `testWidgets` öffnet. Danach blieb ein Test nach „Abmelden“ bei `MobileAuthState.signedIn`, weil `logout()` die lokalen Datenbanken außerhalb der Fake-Uhr schließt. Beides kostete je eine Diagnoserunde (#554). Die Mobile-Instructions nennen keinen der beiden Fälle.

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, nennt nach dem Punkt zu `AppLifecycleListener` die Testnaht `authControllerFactory` mit In-Memory-`LocalDatabase` und Ersatz für `SecureSessionPlatform`.
- Derselbe Abschnitt beschreibt, wie ein Test `MobileAuthController.logout()` mit einer begrenzten `tester.runAsync`-Schleife abwartet.

Non-Goals: Änderungen an App-Code oder Tests; die Testnaht und die Beispieltests kommen aus PR #552.

## Capabilities

### Modified Capabilities
- agent-workflows: Mobile-Instructions nennen die Testnaht für Widget-Tests gegen `GainerMobileApp` und das Abwarten des Abmeldens.
