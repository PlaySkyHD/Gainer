import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/waist_import_ledger.dart';
import 'package:gainer_mobile/data/repositories/health/health_waist_sync.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';

import 'waist_import_oracle.dart';

const _yesterday = '2026-12-11';
const _today = '2026-12-12';

const OracleTape _early = (id: 'early', cm: 80, hour: 0);
const OracleTape _late = (id: 'late', cm: 81, hour: 9);
const OracleTape _sameTime = (id: 'same-time', cm: 82, hour: 9);

/// Ein Tag in Apple Health und in Gainer; [zoneShifted] rückt die Messung kurz
/// nach Mitternacht auf den Vortag.
class _World {
  _World({required this.newestFirst});

  /// Ob Apple Health die zuletzt angekommene Messung zuerst liefert.
  final bool newestFirst;
  final tapes = <OracleTape>[];
  bool zoneShifted = false;

  /// In der Pause sammeln sich Änderungen für den nächsten Lauf.
  bool paused = false;
  WaistImportLedger ledger = WaistImportLedger.parse(null);
  final stored = <String, double?>{};
  final oracle = WaistImportOracle();

  void toggle(OracleTape tape) {
    if (!tapes.remove(tape)) tapes.add(tape);
  }

  void enter(double? cm) => stored[_today] = oracle.stored[_today] = cm;

  Map<String, List<OracleTape>> get _visible {
    final days = <String, List<OracleTape>>{};
    for (final tape in tapes) {
      final day = zoneShifted && tape == _early ? _yesterday : _today;
      (days[day] ??= []).add(tape);
    }
    return days;
  }

  void run() {
    if (paused) return;
    final visible = _visible;
    visible.forEach((day, tapes) {
      final candidate = _candidate(day, tapes);
      stored[day] =
          ledger.replacementFor(candidate, stored[day]) ?? stored[day];
      ledger = ledger.noted(candidate, stored[day]);
    });
    // Wie nach einem Neustart: nur, was gespeichert ist, zählt.
    ledger = WaistImportLedger.parse(jsonDecode(jsonEncode(ledger.toJson())));
    oracle.run(visible);
  }

  /// Über die Zusammenfassung der App, damit auch die Lieferreihenfolge zählt.
  HealthWaistCandidate _candidate(String day, List<OracleTape> tapes) {
    final summary = healthWaistCandidates([
      for (final tape in newestFirst ? tapes.reversed : tapes)
        WaistSample(
          uuid: tape.id,
          measuredAtUtc: DateTime(2026, 12, 12, tape.hour).toUtc(),
          centimeters: tape.cm,
          sourceName: 'Maßband',
        ),
    ]).single;
    return (
      localDate: day,
      latest: summary.latest,
      latestAtUtc: summary.latestAtUtc,
      probeIds: summary.probeIds,
      valuesOfDay: summary.valuesOfDay,
    );
  }
}

final _steps = <String, void Function(_World)>{
  'frühe Messung kommt oder geht': (world) => world.toggle(_early),
  'späte Messung kommt oder geht': (world) => world.toggle(_late),
  'zeitgleiche Messung kommt oder geht': (world) => world.toggle(_sameTime),
  'Eingabe 75': (world) => world.enter(75),
  'Eingabe wie die frühe Messung': (world) => world.enter(_early.cm),
  'geleert': (world) => world.enter(null),
  'Zeitzone wechselt': (world) => world.zoneShifted = !world.zoneShifted,
  'Pause beginnt oder endet': (world) => world.paused = !world.paused,
};

void main() {
  for (final newestFirst in const [false, true]) {
    test('alle Folgen aus fünf Schritten ergeben das Soll der Tabelle, die '
        'neueste ${newestFirst ? 'zuerst' : 'zuletzt'} geliefert', () {
      final sequences = pow(_steps.length, _length).toInt();
      for (var number = 0; number < sequences; number++) {
        _play(number, _World(newestFirst: newestFirst));
      }
    });
  }
}

const _length = 5;

/// Spielt die Folge mit der Nummer [number] und vergleicht nach jedem Schritt.
void _play(int number, _World world) {
  final names = _steps.keys.toList();
  final done = <String>[];
  for (var i = 0, rest = number; i < _length; i++) {
    final name = names[rest % names.length];
    rest ~/= names.length;
    done.add(name);
    _steps[name]!(world);
    world.run();
    for (final day in const [_yesterday, _today]) {
      final expected = world.oracle.stored[day];
      if (world.stored[day] != expected) {
        fail(
          '$day: ${world.stored[day]} statt $expected nach '
          '${done.join(' → ')}',
        );
      }
    }
  }
}
