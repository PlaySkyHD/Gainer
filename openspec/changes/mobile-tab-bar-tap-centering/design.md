# Design

## Context

`WidgetTester.ensureVisible` ruft in Flutter 3.47.7 nur `Scrollable.ensureVisible(element(finder))` mit Standard-Alignment 0.0 auf. `scrollUntilVisible` endet, sobald die Zeile gebaut und im Viewport ist, auch wenn die schwebende Tab-Leiste sie überlagert. Beleg der funktionierenden Sequenz: `apps/mobile/test/ui/core/shell/more_screen_privacy_policy_test.dart`.

## Goals / Non-Goals

**Goals:** eine ausführbare Regel für Tipps auf überlagerte Zeilen in Tab-Screens, die mit #662 verträglich ist.

**Non-Goals:** Neuformulierung der Lazy-Listenregel (#662), Produkt- oder Teständerungen, neue Utilities.

## Decisions

- Eigener Absatz direkt nach der Listenregel statt Umformulierung derselben Zeile: #662 ersetzt die Listenregel und erhält diesen Absatz; beide Issues lassen sich in jeder Reihenfolge liefern.
- Reihenfolge im Absatz: bauen (`scrollUntilVisible`), mittig ausrichten, pumpen, tippen.
- Neue ADDED-Anforderung statt Verlängerung einer bestehenden.

## Risks / Trade-offs

- Die Regel ist Prosa; ein mechanischer Wortlaut-Test wäre Ballast. Beleg bleibt der bestehende Beispieltest.
