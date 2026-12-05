## ADDED Requirements

### Requirement: Mobile-Instructions für Tipps unter der schwebenden Tab-Leiste
Die Mobile-Instructions SHALL im Abschnitt „Prüfen“ in einem eigenen Absatz nach der Listenregel verlangen, dass ein Test vor einem `tap` auf eine Listenzeile eines Tab-Screens mit schwebender Tab-Leiste die gebaute Zeile mit `Scrollable.ensureVisible(…, alignment: 0.5)` und `pumpAndSettle` mittig ausrichtet. `tester.ensureVisible` ohne Alignment SHALL nicht als gleichwertig gelten.

#### Scenario: Zeile unter der Tab-Leiste
- **GIVEN** ein Widget-Test hat eine Listenzeile im Tab „Mehr“ mit `scrollUntilVisible` gebaut, und sie liegt unter der `GainerFloatingTabBar`
- **WHEN** der Agent der Regel folgt
- **THEN** richtet er sie mit `Scrollable.ensureVisible(tester.element(row), alignment: 0.5)` und `pumpAndSettle` mittig aus, bevor er tippt, und Flutter meldet kein „would not hit test“.

#### Scenario: tester.ensureVisible als Ersatz
- **GIVEN** ein Agent will statt der Zentrierung `tester.ensureVisible(row)` verwenden
- **WHEN** er die Mobile-Instructions liest
- **THEN** erkennt er, dass dieser Aufruf ohne Alignment nicht als gleichwertig gilt.

#### Scenario: Prüfung ohne Tipp
- **GIVEN** ein Test prüft eine Zeile nur auf Existenz oder als Golden
- **WHEN** der Agent die Regel liest
- **THEN** zentriert er die Zeile nicht pauschal, weil die Regel nur Tipps unter der schwebenden Tab-Leiste betrifft.
