# Design

## Ursache

`testWidgets` läuft in einer Fake-Zone. Ihre Microtasks und Timer laufen nur, wenn `pump`, `pumpAndSettle` oder die Schleife in `AutomatedTestWidgetsFlutterBinding.runTest` sie abarbeiten. Die Schleife arbeitet sie nur ab, nachdem ein `runAsync` fertig ist (`flutter_test/lib/src/binding.dart`, „Resolve interplay between fake async and real async calls“, Flutter 3.47.9).

`WatchSessionCoordinator.activate()` hängt `_apply` in der Fake-Zone an `_queue`, `settle()` gibt `_queue` zurück. `await tester.runAsync(coordinator.settle)` wartet in echter Zeit auf diese Fake-Zeit-Arbeit:

- Läuft `_apply` vollständig im Abarbeiten der Fake-Microtasks durch, endet `runAsync` (Normalfall, lokal immer grün).
- Wartet `_apply` auf ein Future, das erst in der echten Ereignisschleife fertig wird, läuft die Fortsetzung dort synchron weiter. Das nächste `await` auf ein fertiges Fake-Zeit-Future landet wieder in der Fake-Zone. Dort arbeitet während `runAsync` niemand die Microtasks ab, `_queue` endet nie, und `runAsync` wartet bis zum Test-Timeout.

Ein solches Future entsteht, wenn eine Datenbankoperation aus der echten Zone die Sperre von Drift (`Lock` in `drift/src/utils/synchronized.dart`) hält, während `_apply` über `_loadHistory` liest. Die Lesung reiht sich dann hinter das echte Future ein.

## Nachstellung

Der Test „erster Abgleich endet, während eine Datenbankoperation aus runAsync die Sperre hält“ ruft `setUpShell(tester, holdDatabaseLock: true)`. Vor `coordinator.activate()` startet `_holdDatabaseLock` in `runAsync` ohne `await` eine Transaktion `account.database.transaction(() => Future<void>.delayed(100 ms))`.

| Form | Ergebnis |
| --- | --- |
| `await tester.runAsync(coordinator.settle)` | endet nicht; äußeres `timeout -s INT 90` meldet „did not complete“ |
| `_runWithFrames(tester, coordinator.settle, …)` | endet nach rund 120 ms, Test grün |
| beide Formen ohne gehaltene Sperre | grün |

Welche Operation in der CI die Sperre hält oder auf anderem Weg ein echtes Future in `_apply` bringt, ist nicht belegt (offene Restfrage). Möglicher Kandidat, nicht verifiziert: `account.activeWorkout.load()` läuft in `setUpShell` in `runAsync` und stößt Ladevorgänge ohne `await` an, etwa `RestTimerController.load()`, das den Store liest; sie können über das Ende von `runAsync` hinaus laufen. Der Fix hängt nicht von der Antwort ab.

## Entscheidung

`_runWithFrames` startet `action` in der Fake-Zone ohne `await` und wechselt höchstens 50-mal zwischen `runAsync(Future.delayed(10 ms))` (echte Arbeit läuft weiter) und `pump(100 ms)` (Fake-Microtasks, Timer und Frames). Damit kommt Arbeit voran, die echte und Fake-Zeit mischt. Endet `action` nicht, scheitert der Test nach höchstens 50 Runden (5 s Fake-Zeit) mit `reason`, statt nach 10 Minuten mit einem Folgefehler aus dem Tear-down. Die Werte stammen aus `_settleDispose`, das in der CI schon so lief. Ein Fehler von `action` wird festgehalten und nach der Schleife mit seinem Stack geworfen. Ohne das beendete ein Fehler in der Fake-Zone den Test vorzeitig, während der Rumpf weiterläuft, mit Folgefehlern wie bei #917.

`drainCommands` läuft damit in der Fake-Zone statt in der echten, wie die Aufrufe aus `activate()` und `resync()` im selben Test.

Verworfen:

- Kürzerer Timeout per `--timeout` oder `dart_test.yaml`: beendet einen hängenden `testWidgets` nicht (#917, gemessen mit Flutter 3.47.9).
- Wartefunktion am Koordinator, die selbst pumpt: Produktcode kennt keinen `WidgetTester`; `settle()` bleibt unverändert.
- `pumpAndSettle` statt `runAsync`: lässt echte Arbeit (Datenbank) nicht weiterlaufen.
