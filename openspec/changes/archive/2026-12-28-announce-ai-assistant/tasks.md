# Tasks

## 1. Verbindungsstand

- [x] 1.1 `AssistantConnections` am `AccountScope`; `listConnectors` und `removeConnector` leiten dorthin. Prüfung: `assistant_connections_test.dart` (unbekannt, verbunden, leer, Fehler behält den Stand, eine Anfrage gleichzeitig, veraltete Antwort, offline).

## 2. Anleitung und Umbenennung

- [x] 2.1 Screen „KI-Assistent“ und Anleitung mit Passkey-Schritt, Fußnoten und Kopiertext. Prüfung: `connected_apps_screen_test.dart` (Passkey vorhanden, fehlend, angelegt, Ladefehler, offline; Kopieren gelingt und scheitert; Textgröße 2,0).
- [x] 2.2 Gruppe „KI-Assistent“ unter „Mehr“. Prüfung: `assistant_more_section_test.dart`, `more_graphit_test.dart` und `more_screen_navigation_test.dart`.

## 3. Sheet nach dem Start

- [x] 3.1 `ReleaseNotesPrompt` meldet seine Entscheidung. Prüfung: `release_notes_prompt_test.dart`.
- [x] 3.2 Beide Sheets und `AssistantPrompt` samt Merker. Prüfung: `assistant_prompt_test.dart`, je Bedingung ein Fall, zwei Konten, 320 pt bei Textgröße 1,4 und 2,0; Goldens je Sheet in Hell.

## 4. Freigabeseite

- [x] 4.1 Hinweistext in `ConnectorConsentPage.cs`. Prüfung: `ConnectorOAuthEndpointTests` (die Seite rendert); `git grep -n 'Verbundene Apps' -- apps/mobile/lib src` endet mit Exit 1.

## 5. Abschluss

- [x] 5.1 `flutter analyze`, `dart format`, Lints, betroffene Tests laut `scripts/affected_flutter_tests.py`, alle Goldens und `openspec validate --strict` ohne Befund.
