import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sharing/share_link_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_status.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_feature.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_sheet.dart';
import 'package:gainer_mobile/ui/features/sharing/share_links_screen.dart';

import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';

/// Fester Zeitpunkt mittags für Datumsangaben in Tests und Goldens.
final shareNow = DateTime.utc(2026, 12, 10, 12);

const shareWorkoutId = '10000000-0000-4000-8000-000000000001';
const shareCardioSessionId = '40000000-0000-4000-8000-000000000004';
const sharePath = '/s/abcdefghijklmnopqrstuv';
const shareOrigin = 'https://api.gainer.example';

/// Ersatz für das Repository: Antworten und Fehler sind vorgegeben, jede
/// Anfrage wird festgehalten.
class FakeShareLinkRepository implements ShareLinkRepository {
  FakeShareLinkRepository({this.online = true});

  @override
  final bool online;

  final drafts = <ShareLinkDraft>[];
  final revoked = <String>[];
  int listCalls = 0;

  /// Antwort auf das Erstellen; mit [createGate] erst nach dessen Abschluss.
  CreatedShareLink created = CreatedShareLink(
    id: '20000000-0000-4000-8000-000000000002',
    url: Uri.parse('$shareOrigin$sharePath'),
    title: 'Push A',
    expiresAt: DateTime.utc(2027, 1, 9, 12),
  );
  ShareLinkFailure? createFailure;
  Completer<void>? createGate;

  List<ShareLinkSummary> links = [];
  ShareLinkFailure? listFailure;
  ShareLinkFailure? revokeFailure;

  final ValueNotifier<int?> _count = ValueNotifier(null);

  @override
  ValueListenable<int?> get activeCount => _count;

  @override
  Future<CreatedShareLink> create(ShareLinkDraft draft) async {
    drafts.add(draft);
    await createGate?.future;
    if (createFailure case final failure?) throw ShareLinkException(failure);
    return created;
  }

  @override
  Future<List<ShareLinkSummary>> list() async {
    listCalls++;
    if (listFailure case final failure?) throw ShareLinkException(failure);
    _count.value = links.length;
    return List.of(links);
  }

  @override
  Future<void> revoke(String id) async {
    revoked.add(id);
    if (revokeFailure case final failure?) throw ShareLinkException(failure);
    links = [
      for (final link in links)
        if (link.id != id) link,
    ];
  }
}

class FakeUrlShare implements UrlSharePlatform {
  final urls = <Uri>[];

  @override
  Future<void> shareUrl(Uri url) async => urls.add(url);
}

class FakeExternalUrls implements ExternalUrlPlatform {
  final urls = <Uri>[];

  @override
  Future<void> openExternalUrl(Uri url) async => urls.add(url);
}

/// Teilen-Links mit Ersatz für Repository, Sync, Teilen und Browser.
/// [heartRate] beantwortet die Frage nach einer Pulsreihe; null lässt sie
/// weg wie eine Shell ohne Training.
class ShareLinkTestBed {
  ShareLinkTestBed({bool online = true, int pending = 0, this.heartRate})
    : repository = FakeShareLinkRepository(online: online),
      status = ValueNotifier(SyncStatus(pendingCount: pending));

  final bool? heartRate;

  /// Ziele, für die das Sheet nach einer Pulsreihe gefragt hat.
  final heartRateTargets = <ShareLinkTarget>[];

  final FakeShareLinkRepository repository;
  final ValueNotifier<SyncStatus> status;
  final share = FakeUrlShare();
  final externalUrls = FakeExternalUrls();
  int syncCalls = 0;

  late final ShareLinkFeature feature = ShareLinkFeature(
    repository: repository,
    synchronize: () async => syncCalls++,
    syncStatus: status,
    share: share,
    externalUrls: externalUrls,
    heartRateAvailable: switch (heartRate) {
      null => null,
      final available => (target) async {
        heartRateTargets.add(target);
        return available;
      },
    },
    clock: () => shareNow,
  );
}

ShareLinkSummary shareSummary({
  required String id,
  required String title,
  ShareLinkTarget target = const ShareLinkTarget.workout(shareWorkoutId),
  ShareLinkContents contents = const ShareLinkContents(
    meals: false,
    heartRate: false,
  ),
  DateTime? createdAt,
  DateTime? expiresAt,
  String? displayName,
}) => ShareLinkSummary(
  id: id,
  target: target,
  title: title,
  contents: contents,
  createdAt: createdAt ?? DateTime.utc(2026, 12, 8, 12),
  expiresAt: expiresAt,
  displayName: displayName,
);

/// Fängt `Clipboard.setData` ab und liefert die kopierten Texte.
List<String> captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

final shareWorkout = Workout(
  workoutId: shareWorkoutId,
  title: 'Push A',
  startedAtUtc: DateTime.utc(2026, 12, 8, 12),
  endedAtUtc: DateTime.utc(2026, 12, 8, 13),
  previousValueSource: PreviousValueSource.exercise,
);

/// Lauf mit Strecke und Puls am 8. Dezember (synthetisch).
final shareCardioSession = CardioSession(
  sessionId: shareCardioSessionId,
  activityType: CardioActivityType.running,
  startedAtUtc: DateTime.utc(2026, 12, 8, 7),
  endedAtUtc: DateTime.utc(2026, 12, 8, 7, 30),
  heartRateBpm: const [140, 142, 145],
  rrIntervalsMs: const [],
  distanceKm: 5.2,
  trackStats: CardioTrackStats(elevationGainM: 20),
  createdAtUtc: DateTime.utc(2026, 12, 8, 7, 30),
  updatedAtUtc: DateTime.utc(2026, 12, 8, 7, 30),
);

/// Öffnet das Teilen-Sheet eines Trainings bzw. Tags über eine Taste; mit
/// [kind] Woche ab 30. November oder Monat November 2026.
Future<void> openShareSheet(
  WidgetTester tester,
  ShareLinkTestBed bed, {
  bool day = false,
  ShareLinkKind? kind,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  double height = 844,
}) async {
  phoneSize(tester, height: height);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      brightness: brightness,
      home: Builder(
        builder: (context) => CupertinoPageScaffold(
          child: Center(
            child: CupertinoButton(
              onPressed: () => _open(
                context,
                bed,
                kind ?? (day ? ShareLinkKind.day : ShareLinkKind.workout),
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

Future<void> _open(
  BuildContext context,
  ShareLinkTestBed bed,
  ShareLinkKind kind,
) => switch (kind) {
  ShareLinkKind.workout => showWorkoutShareLinkSheet(
    context,
    feature: bed.feature,
    workout: shareWorkout,
  ),
  ShareLinkKind.day => showDayShareLinkSheet(
    context,
    feature: bed.feature,
    localDate: '2026-12-08',
  ),
  ShareLinkKind.week => showWeekShareLinkSheet(
    context,
    feature: bed.feature,
    monday: LocalDay(2026, 11, 30),
  ),
  ShareLinkKind.month => showMonthShareLinkSheet(
    context,
    feature: bed.feature,
    month: LocalDay(2026, 11, 17),
  ),
  ShareLinkKind.cardio => showCardioShareLinkSheet(
    context,
    feature: bed.feature,
    session: shareCardioSession,
  ),
};

Future<void> openShareLinks(
  WidgetTester tester,
  ShareLinkTestBed bed, {
  double textScale = 1,
  Brightness brightness = Brightness.light,
  double height = 844,
}) async {
  phoneSize(tester, height: height);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      brightness: brightness,
      home: ShareLinksScreen(feature: bed.feature),
    ),
  );
  await tester.pumpAndSettle();
}

/// Tippt „Link erstellen“, nachdem die Taste ins Bild gescrollt ist.
Future<void> tapCreate(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('share-link-create')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('share-link-create')));
  await tester.pumpAndSettle();
}
