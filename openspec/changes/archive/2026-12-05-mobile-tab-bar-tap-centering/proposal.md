# Proposal

## Why

In #632 / PR #639 traf ein Widget-Test-Tipp auf die Datenschutzzeile im Tab „Mehr“ trotz `scrollUntilVisible` die schwebende `GainerFloatingTabBar`; Flutter meldete „would not hit test“. `scrollUntilVisible` kann die Zeile am unteren Rand stehen lassen, wo die Tab-Leiste sie überlagert. Die Mobile-Instructions nennen dafür keine Regel; der Workaround steht nur im Test `more_screen_privacy_policy_test.dart` (#640).

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: direkt nach der bestehenden Listenregel ein eigener Absatz für Tipps auf Listenzeilen in Tab-Screens mit schwebender Tab-Leiste: Zeile bauen, mit `Scrollable.ensureVisible(tester.element(finder), alignment: 0.5)` mittig ausrichten, `pumpAndSettle`, dann tippen. `tester.ensureVisible` ohne Alignment gilt nicht als gleichwertig.
- Die bestehende Listenregel bleibt unverändert; ihre Verallgemeinerung gehört zu #662.

## Non-Goals

- Kein pauschales Zentrieren jedes Finders, keine reinen Golden-/Existenzprüfungen.
- Keine Änderung an Produktlayout, Tab-Leiste, bestehenden Tests, Golden-PNGs; keine neue Test-Utility, kein Wortlaut-Test.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Zentrierung vor Tipps unter der schwebenden Tab-Leiste.

## Impact

Nur Agent-Regel und Spec. Keine APIs, Datenmodelle, Backend-Komponenten, Security-Auswirkungen oder Breaking Changes. Entwicklerwerkzeug, keine Phase der Kernjourney.
