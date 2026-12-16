# Design

## Context

Siehe proposal.md – Why. `_untilNoActiveWorkout` dreht bis zu 50 Runden aus `settle` und einem Lesen über `_runWithFrames`. Das Lesen darf nicht über `tester.runAsync` laufen, weil das Speichern aus der Fake-Zeit die Sperre von Drift halten kann (#917). `pumpAndSettle` mit Timeout hängt an den Daueranimationen der Shell.

## Goals / Non-Goals

**Goals:** Ein künftiger roter Lauf unterscheidet H1 (Tipp ohne Wirkung) von H2 (Speichern zu langsam); H1 wird möglichst früh als klarer Fehler sichtbar, H2 bekommt mehr Echtzeit ohne höhere Rundenzahl.

**Non-Goals:** Produktcode, andere Tests der Datei, eine größere Obergrenze.

## Decisions

- **Diagnose im Helfer:** Nach der letzten Runde ruft der Helfer `fail` mit „Das Beenden von der Uhr ist gespeichert.“, der Rundenzahl, `find.text(_askTitle).evaluate().isNotEmpty` und `endedAtUtc` des zuletzt gelesenen Trainings. Das bisherige `expect(active, isNull, reason: …)` im Test bleibt, damit das Grep-Szenario erfüllt bleibt. Alternative „nur Rundenzahl erhöhen“ verworfen: verdeckt H1.
- **Echte Wartezeit je Runde:** zusätzlich `tester.runAsync(() => Future<void>.delayed(20 ms))` vor dem Lesen, wie `_settleLogout` in `invitation_link_prompt_test.dart`. Zusammen mit den 6 × 10 ms aus `settle` ergibt das mindestens rund 4 s Echtzeit über 50 Runden. Das Lesen bleibt über `_runWithFrames`.
- **Geprüfter Tipp:** `expect(find.text('Ohne Werte beenden'), findsOneWidget)` vor dem Tipp; `WidgetController.hitTestWarningShouldBeFatal = true` für diesen Test, der vorherige Wert wird per `addTearDown` wiederhergestellt. `warnIfMissed` allein warnt nur. Nach dem Tipp ein `pump()`.

## Risks / Trade-offs

- [Ein Fehlschlag dauert länger, weil jede Runde 20 ms mehr Echtzeit wartet] → Höchstens 1 s zusätzlich je Fehlschlag; der grüne Fall endet beim ersten `null`.
- [Der Flake tritt danach weiter auf] → Die Meldung benennt dann H1 oder H2 für ein Folge-Issue; ein Nachweis über künftige PR-Läufe ist beim Merge nicht möglich.
