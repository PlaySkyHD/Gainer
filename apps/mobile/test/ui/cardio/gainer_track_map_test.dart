import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_pause.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_track_map_data.dart';
import 'package:gainer_mobile/ui/features/cardio/gainer_track_map.dart';

import '../training/training_test_support.dart';

/// Streckenkarte (#823): Farben, Marken, Zeichnung und der Vertrag der
/// Plattformansicht `gainer/track-map`. Alle Punkte sind synthetisch (am
/// Nullpunkt nach Norden).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Punkt [meters] Meter nördlich des Nullpunkts nach [seconds] s.
  GpsTrackPoint point(double seconds, double meters) => GpsTrackPoint(
    offsetMs: (seconds * 1000).round(),
    latitudeE6: (meters / 111195 * 1e6).round(),
    longitudeE6: 0,
  );

  /// [count] Punkte alle [every] s mit [step] m ab [from].
  List<GpsTrackPoint> run({
    required int count,
    required double every,
    required double step,
    double fromSeconds = 0,
    double fromMeters = 0,
  }) => [
    for (var i = 0; i < count; i++)
      point(fromSeconds + i * every, fromMeters + i * step),
  ];

  group('Kartendaten', () {
    test('gleich schnell liegt in der Mitte', () {
      final data = CardioTrackMapData.of(
        GpsTrack(run(count: 20, every: 5, step: 15)),
        const [],
      );
      expect(data.tempo, hasLength(20));
      expect(data.tempo.toSet(), {0.5});
      expect(data.segmentStarts, [0]);
    });

    test('langsam am Anfang, schnell am Ende', () {
      final slow = run(count: 30, every: 10, step: 15);
      final fast = run(
        count: 30,
        every: 5,
        step: 20,
        fromSeconds: 300,
        fromMeters: 450,
      );
      final data = CardioTrackMapData.of(
        GpsTrack([...slow, ...fast]),
        const [],
      );
      expect(data.tempo.first, closeTo(0, 0.01));
      expect(data.tempo.last, closeTo(1, 0.01));
      expect(data.tempo[10], lessThan(data.tempo[45]));
    });

    test('Pausen trennen die Segmente, ohne Linie und Distanz', () {
      final before = run(count: 5, every: 5, step: 15);
      final after = run(
        count: 5,
        every: 5,
        step: 15,
        fromSeconds: 100,
        fromMeters: 200,
      );
      final data = CardioTrackMapData.of(
        GpsTrack([...before, ...after]),
        const [CardioPause(startOffsetSeconds: 30, endOffsetSeconds: 90)],
      );
      expect(data.segmentStarts, [0, 5]);
      expect(data.distanceMeters[4], closeTo(60, 0.5));
      expect(data.distanceMeters[5], data.distanceMeters[4]);
    });

    test('Start, Kilometer und Ziel', () {
      final data = CardioTrackMapData.of(
        GpsTrack(run(count: 26, every: 30, step: 100)),
        const [],
      );
      expect(data.markers.map((marker) => marker.label), [
        'Start',
        '1',
        '2',
        'Ziel',
      ]);
      expect(data.markers.first.isStart, isTrue);
      expect(data.markers.last.isFinish, isTrue);
      // Der Kilometer liegt auf der Linie zwischen den Nachbarpunkten.
      expect(data.markers[1].latitudeE6, closeTo(1000 / 111195 * 1e6, 2));
    });

    test('höchstens 20 Kilometermarken', () {
      expect(CardioTrackMapData.kilometerStep(5), 1);
      expect(CardioTrackMapData.kilometerStep(20), 1);
      expect(CardioTrackMapData.kilometerStep(21), 2);
      expect(CardioTrackMapData.kilometerStep(42), 5);
      expect(CardioTrackMapData.kilometerStep(180), 10);
      expect(CardioTrackMapData.kilometerStep(250), 20);
    });

    test('ein Punkt hat Start ohne Ziel', () {
      final data = CardioTrackMapData.of(GpsTrack([point(0, 0)]), const []);
      expect(data.markers.map((marker) => marker.label), ['Start']);
      expect(data.tempo, [0.5]);
    });
  });

  group('Zeichnung', () {
    setUp(() => GainerTrackMap.debugUseNativeMap = false);
    tearDown(() => GainerTrackMap.debugUseNativeMap = null);

    testWidgets('zeichnet Linie, Marken und den Hinweis ohne Karte', (
      tester,
    ) async {
      final data = CardioTrackMapData.of(
        GpsTrack(run(count: 26, every: 30, step: 100)),
        const [CardioPause(startOffsetSeconds: 300, endOffsetSeconds: 330)],
      );
      await tester.pumpWidget(
        trainingTestApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: GainerTrackMap(
                mode: GainerTrackMapMode.live,
                points: data.points,
                segmentStarts: data.segmentStarts,
                markers: data.markers,
                aspectRatio: 1,
                fallbackNotice: 'Karte ohne Verbindung.',
              ),
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('gainer-track-map-drawing')),
        findsOneWidget,
      );
      expect(find.text('Karte ohne Verbindung.'), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Legende: langsamer bis schneller', (tester) async {
      await tester.pumpWidget(
        trainingTestApp(
          textScale: 2,
          home: const Center(
            child: SizedBox(width: 200, child: GainerTrackTempoLegend()),
          ),
        ),
      );
      expect(find.text('langsamer'), findsOneWidget);
      expect(find.text('schneller'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Farbe von Stahlblau (langsam) zur Textfarbe (schnell)', (
      tester,
    ) async {
      await tester.pumpWidget(trainingTestApp(home: const SizedBox()));
      final colors = GainerDesign.colorsOf(
        tester.element(find.byType(SizedBox)),
      );
      expect(GainerTrackMap.tempoColor(colors, 0), colors.info);
      expect(GainerTrackMap.tempoColor(colors, 1), colors.primaryText);
    });
  });

  group('Plattformansicht', () {
    late List<MethodCall> created;
    late List<MethodCall> mapCalls;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const codec = StandardMethodCodec();

    setUp(() {
      GainerTrackMap.debugUseNativeMap = true;
      created = [];
      mapCalls = [];
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
        call,
      ) async {
        if (call.method == 'create') created.add(call);
        return null;
      });
    });

    tearDown(() {
      GainerTrackMap.debugUseNativeMap = null;
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    });

    /// Fängt die Aufrufe an die Ansicht [id] ab.
    void listen(int id) => messenger.setMockMethodCallHandler(
      MethodChannel('gainer/track-map/$id'),
      (call) async {
        mapCalls.add(call);
        return null;
      },
    );

    int viewId() => (created.single.arguments as Map)['id'] as int;

    Map<Object?, Object?> creationParams() {
      final bytes = (created.single.arguments as Map)['params'] as Uint8List;
      return const StandardMessageCodec().decodeMessage(
        ByteData.sublistView(Uint8List.fromList(bytes)),
      ) as Map<Object?, Object?>;
    }

    /// Meldung der Ansicht [id] an Dart.
    Future<void> fromNative(int id, String method) =>
        messenger.handlePlatformMessage(
          'gainer/track-map/$id',
          codec.encodeMethodCall(MethodCall(method)),
          (_) {},
        );

    Widget live(List<GpsTrackPoint> points, List<int> starts) =>
        trainingTestApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: GainerTrackMap(
                mode: GainerTrackMapMode.live,
                points: points,
                segmentStarts: starts,
                interactive: true,
                aspectRatio: 1,
                fallbackNotice: 'Karte ohne Verbindung.',
              ),
            ),
          ),
        );

    testWidgets('live: Parameter, neue Punkte, verschoben und zurück', (
      tester,
    ) async {
      final points = run(count: 3, every: 5, step: 15);
      await tester.pumpWidget(live(points, const [0]));
      await tester.pump();

      expect(created, hasLength(1));
      final args = created.single.arguments as Map;
      expect(args['viewType'], 'gainer/track-map');
      final params = creationParams();
      expect(params['mode'], 'live');
      expect(params['latitudesE6'], [for (final p in points) p.latitudeE6]);
      expect(params['longitudesE6'], [0, 0, 0]);
      expect(params['segmentStarts'], [0]);
      expect(params['interactive'], isTrue);
      expect(params.containsKey('colors'), isFalse);
      expect(
        find.byKey(const ValueKey('gainer-track-map-drawing')),
        findsNothing,
      );
      expect(find.text('Karte ohne Verbindung.'), findsNothing);

      final id = viewId();
      listen(id);
      final more = [
        ...points,
        ...run(count: 2, every: 5, step: 15, fromSeconds: 60, fromMeters: 60),
      ];
      await tester.pumpWidget(live(more, const [0, 3]));
      expect(mapCalls.single.method, 'append');
      final append = mapCalls.single.arguments as Map;
      expect(append['latitudesE6'], [
        for (final p in more.skip(3)) p.latitudeE6,
      ]);
      expect(append['segmentStarts'], [3]);

      // Verschoben: „Zurück zur Position“ schickt `recenter`.
      await fromNative(id, 'userMoved');
      await tester.pump();
      final recenter = find.byKey(const ValueKey('gainer-track-map-recenter'));
      expect(recenter, findsOneWidget);
      expect(find.text('Zurück zur Position'), findsOneWidget);
      await tester.tap(recenter);
      await tester.pump();
      expect(mapCalls.last.method, 'recenter');
      expect(recenter, findsNothing);
    });

    testWidgets('live: Hell/Dunkel-Wechsel behält Ansicht und Kanal', (
      tester,
    ) async {
      Widget liveIn(Brightness brightness, List<GpsTrackPoint> points) =>
          trainingTestApp(
            brightness: brightness,
            home: Center(
              child: SizedBox(
                width: 300,
                child: GainerTrackMap(
                  mode: GainerTrackMapMode.live,
                  points: points,
                  segmentStarts: const [0],
                  interactive: true,
                  aspectRatio: 1,
                ),
              ),
            ),
          );
      final points = run(count: 3, every: 5, step: 15);
      await tester.pumpWidget(liveIn(Brightness.dark, points));
      await tester.pump();
      final id = viewId();
      listen(id);

      // Live färbt MapKit selbst; ein Wechsel legt keine neue Ansicht an.
      await tester.pumpWidget(liveIn(Brightness.light, points));
      await tester.pump();
      await tester.pumpWidget(liveIn(Brightness.dark, points));
      await tester.pump();
      expect(created, hasLength(1));

      final more = [
        ...points,
        ...run(count: 1, every: 5, step: 15, fromSeconds: 60, fromMeters: 60),
      ];
      await tester.pumpWidget(liveIn(Brightness.dark, more));
      expect(created, hasLength(1));
      expect(mapCalls.single.method, 'append');
      expect((mapCalls.single.arguments as Map)['latitudesE6'], [
        more.last.latitudeE6,
      ]);
    });

    testWidgets('Ladefehler zeigt die Zeichnung mit Hinweis', (tester) async {
      await tester.pumpWidget(live(run(count: 3, every: 5, step: 15), [0]));
      await tester.pump();
      final id = viewId();

      await fromNative(id, 'loadFailed');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('gainer-track-map-drawing')),
        findsOneWidget,
      );
      expect(find.text('Karte ohne Verbindung.'), findsOneWidget);

      await fromNative(id, 'loadFinished');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('gainer-track-map-drawing')),
        findsNothing,
      );
      expect(find.text('Karte ohne Verbindung.'), findsNothing);
    });

    testWidgets('Detail: Farben je Punkt, Marken, Antippen', (tester) async {
      final data = CardioTrackMapData.of(
        GpsTrack(run(count: 26, every: 30, step: 100)),
        const [],
      );
      var taps = 0;
      await tester.pumpWidget(
        trainingTestApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: GainerTrackMap(
                mode: GainerTrackMapMode.detail,
                points: data.points,
                segmentStarts: data.segmentStarts,
                tempo: data.tempo,
                markers: data.markers,
                aspectRatio: 4 / 3,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final params = creationParams();
      expect(params['mode'], 'detail');
      expect(params['interactive'], isFalse);
      expect(params['colors'], hasLength(26));
      expect(params['markers'], [
        for (final marker in data.markers) marker.toPlatform(),
      ]);

      // `userMoved` gilt nur live.
      await fromNative(viewId(), 'userMoved');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('gainer-track-map-recenter')),
        findsNothing,
      );

      await tester.tap(find.byType(GainerTrackMap));
      expect(taps, 1);
    });

    testWidgets('Detail: Hell/Dunkel-Wechsel färbt die Linie neu', (
      tester,
    ) async {
      final data = CardioTrackMapData.of(
        GpsTrack(run(count: 26, every: 30, step: 100)),
        const [],
      );
      Widget detail(Brightness brightness) => trainingTestApp(
        brightness: brightness,
        home: Center(
          child: SizedBox(
            width: 300,
            child: GainerTrackMap(
              mode: GainerTrackMapMode.detail,
              points: data.points,
              segmentStarts: data.segmentStarts,
              tempo: data.tempo,
              markers: data.markers,
              aspectRatio: 4 / 3,
            ),
          ),
        ),
      );
      List<int> colorsNow() {
        final colors = GainerDesign.colorsOf(
          tester.element(find.byType(GainerTrackMap)),
        );
        return [
          for (final t in data.tempo)
            GainerTrackMap.tempoColor(colors, t).toARGB32(),
        ];
      }

      Map<Object?, Object?> paramsOf(MethodCall call) {
        final bytes = (call.arguments as Map)['params'] as Uint8List;
        return const StandardMessageCodec().decodeMessage(
          ByteData.sublistView(Uint8List.fromList(bytes)),
        ) as Map<Object?, Object?>;
      }

      await tester.pumpWidget(detail(Brightness.dark));
      await tester.pump();
      final dark = colorsNow();
      expect(created, hasLength(1));
      expect(paramsOf(created.last)['colors'], dark);

      await tester.pumpWidget(detail(Brightness.light));
      await tester.pump();
      final light = colorsNow();
      expect(light, isNot(dark));
      // Die Plattformansicht nimmt Farben nur beim Anlegen; sie entsteht neu.
      expect(created, hasLength(2));
      expect(paramsOf(created.last)['colors'], light);

      // Ohne Farbwechsel bleibt dieselbe Ansicht.
      await tester.pumpWidget(detail(Brightness.light));
      await tester.pump();
      expect(created, hasLength(2));
    });
  });
}
