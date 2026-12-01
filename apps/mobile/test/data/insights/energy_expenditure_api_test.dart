import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/observed_expenditure_source.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';

Map<String, Object?> _window({
  required String from,
  required String through,
  int? observed,
  double? trend,
  List<String> reasons = const [],
}) => {
  'algorithmVersion': 'tdee-observed-v1',
  'windowFrom': from,
  'windowThrough': through,
  'completeDays': observed == null ? 11 : 26,
  'weighIns': 24,
  'avgIntakeKcal': 2810,
  'trendKgPerWeek': trend,
  'energyDensityKcalPerKg': trend == null ? null : 5500,
  'observedTdeeKcal': observed,
  'formulaTdeeKcal': 2587,
  'observedWeight': observed == null ? null : 0.69,
  'blendedTdeeKcal': observed == null ? null : 2573,
  'reasons': reasons,
};

void main() {
  test('liest den beobachteten Gesamtumsatz samt Vorwoche', () async {
    late Uri requestUri;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final subscription = server.listen((request) async {
      requestUri = request.uri;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          ..._window(
            from: '2026-11-02',
            through: '2026-11-29',
            observed: 2566,
            trend: 0.31,
          ),
          'previousWeek': _window(
            from: '2026-10-26',
            through: '2026-11-22',
            trend: 0.2,
            reasons: ['notEnoughCompleteDays'],
          ),
        }),
      );
      await request.response.close();
    });
    final api = ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: Uri(
          scheme: 'http',
          host: server.address.address,
          port: server.port,
        ),
        allowInsecureLoopbackForDevelopment: true,
      ),
    );
    try {
      final result = (await api.getEnergyExpenditure()).toDomain();

      expect(requestUri.path, '/api/v1/insights/energy-expenditure');
      expect(requestUri.queryParameters, {'timeZone': 'Europe/Berlin'});
      expect(result.current.observedTdeeKcal, 2566);
      expect(result.current.trendKgPerWeek, 0.31);
      expect(result.current.observedWeight, 0.69);
      expect(result.current.windowThrough, '2026-11-29');
      expect(result.previousWeek.observedTdeeKcal, isNull);
      expect(result.previousWeek.reasons, ['notEnoughCompleteDays']);
    } finally {
      api.close();
      await subscription.cancel();
      await server.close(force: true);
    }
  });

  group('Tages-Cache', () {
    const value = ObservedExpenditure(
      current: ObservedExpenditureWindow(
        algorithmVersion: 'tdee-observed-v1',
        windowFrom: '2026-11-02',
        windowThrough: '2026-11-29',
        completeDays: 26,
        weighIns: 24,
      ),
      previousWeek: ObservedExpenditureWindow(
        algorithmVersion: 'tdee-observed-v1',
        windowFrom: '2026-10-26',
        windowThrough: '2026-11-22',
        completeDays: 20,
        weighIns: 20,
      ),
    );

    test('lädt je Tag einmal', () async {
      var now = DateTime(2026, 11, 30, 9);
      var loads = 0;
      final source = ObservedExpenditureSource(
        load: () async {
          loads++;
          return value;
        },
        clock: () => now,
      );

      expect(await source.read(), same(value));
      expect(await source.read(), same(value));
      expect(loads, 1);
      now = DateTime(2026, 12, 1, 0, 5);
      await source.read();
      expect(loads, 2);
    });

    test('eine hängende Anfrage ergibt nach der Wartezeit null', () async {
      final source = ObservedExpenditureSource(
        load: () => Completer<ObservedExpenditure>().future,
        clock: () => DateTime(2026, 11, 30, 9),
        timeout: const Duration(milliseconds: 10),
      );

      expect(await source.read(), isNull);
    });

    test('Fehler ergeben null und werden nicht gespeichert', () async {
      var fail = true;
      var loads = 0;
      final source = ObservedExpenditureSource(
        load: () async {
          loads++;
          if (fail) throw const SocketException('offline');
          return value;
        },
        clock: () => DateTime(2026, 11, 30, 9),
      );

      expect(await source.read(), isNull);
      fail = false;
      expect(await source.read(), same(value));
      expect(loads, 2);
    });
  });
}
