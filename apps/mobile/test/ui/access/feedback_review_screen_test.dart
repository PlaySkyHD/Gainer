import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/feedback_api_models.dart';
import 'package:gainer_mobile/data/repositories/feedback/feedback_review_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/feedback/feedback.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/feedback_detail_screen.dart';
import 'package:gainer_mobile/ui/features/access/feedback_review_screen.dart';

const _unitsId = '10000000-0000-4000-8000-000000000001';
const _plainId = '20000000-0000-4000-8000-000000000002';
const _unitsText = 'Nach 82 kg und 2400 kcal stürzt die App ab';
const _plainText = 'Bitte eine Pause-Taste in der Live Activity.';

void main() {
  testWidgets('list shows category, meta, email, preview and kg/kcal badge', (
    tester,
  ) async {
    final repository = _FakeReviewRepository();
    await _pumpList(tester, repository);

    expect(find.text('Neu 2'), findsOneWidget);
    expect(find.text('Angeschaut'), findsOneWidget);
    expect(find.text('Erledigt'), findsOneWidget);
    expect(find.text('Fehler'), findsOneWidget);
    expect(find.text('Wunsch'), findsOneWidget);
    expect(
      find.textContaining('Training · App/1.4.0 (212) · '),
      findsOneWidget,
    );
    expect(find.textContaining('Verbundene App/Claude · '), findsOneWidget);
    expect(find.text('anna@example.test'), findsOneWidget);
    expect(find.text('ben@example.test'), findsOneWidget);
    expect(find.text(_unitsText), findsOneWidget);
    // Nur der Text mit Zahlen und Einheit bekommt das Badge.
    expect(find.text(feedbackUnitBadge), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('feedback-$_unitsId')),
        matching: find.text(feedbackUnitBadge),
      ),
      findsOneWidget,
    );
    expect(repository.lists, [FeedbackListFilter.newEntries]);
  });

  testWidgets('empty status shows the empty state', (tester) async {
    final repository = _FakeReviewRepository();
    await _pumpList(tester, repository);

    await tester.tap(find.text('Erledigt'));
    await tester.pumpAndSettle();

    expect(repository.lists.last, FeedbackListFilter.done);
    expect(find.text(feedbackEmptyMessage), findsOneWidget);
  });

  testWidgets('load error shows a hint and retries', (tester) async {
    final repository = _FakeReviewRepository()..listFails = true;
    await _pumpList(tester, repository);

    expect(find.text(feedbackLoadError), findsOneWidget);
    repository.listFails = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    expect(find.text(_plainText), findsOneWidget);
  });

  testWidgets('detail marks unit values and shows the hint', (tester) async {
    final repository = _FakeReviewRepository();
    await _pumpList(tester, repository);

    await tester.tap(find.text(_unitsText));
    await tester.pumpAndSettle();

    expect(repository.opened, [_unitsId]);
    expect(find.text('Bereich'), findsOneWidget);
    expect(find.text('Training'), findsOneWidget);
    expect(find.text('Quelle'), findsOneWidget);
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('1.4.0 (212)'), findsOneWidget);
    expect(find.text('E-Mail'), findsOneWidget);
    expect(find.text('anna@example.test'), findsOneWidget);
    expect(find.text('Eingang'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Angeschaut'), findsOneWidget);
    expect(find.text(feedbackUnitHint), findsOneWidget);
    expect(_markedValues(tester), ['82 kg', '2400 kcal']);
  });

  testWidgets('detail without unit values marks nothing', (tester) async {
    await _pumpDetail(tester, _FakeReviewRepository(), _plainId);

    expect(find.text(feedbackUnitHint), findsNothing);
    expect(_markedValues(tester), isEmpty);
  });

  testWidgets('adopting opens a GitHub URL without personal data', (
    tester,
  ) async {
    final repository = _FakeReviewRepository();
    final urls = _FakeExternalUrls();
    await _pumpDetail(tester, repository, _plainId, urls: urls);

    await tester.tap(find.text(feedbackAdoptLabel));
    await tester.pumpAndSettle();

    final url = urls.opened.single;
    expect(url.host, 'github.com');
    expect(url.path, '/PlaySkyHD/Gainer/issues/new');
    expect(url.queryParameters['labels'], 'enhancement');
    expect(url.queryParameters['title'], startsWith('[Feedback] '));
    final link = Uri.decodeFull(url.toString());
    expect(link, contains(_plainText));
    expect(link, isNot(contains('ben@example.test')));
    expect(link, isNot(contains(_plainId)));
    expect(link, isNot(contains('2026')));
    expect(repository.statusChanges, [(_plainId, FeedbackStatus.adopted)]);
    expect(find.text('Übernommen'), findsOneWidget);
    expect(find.text(feedbackAdoptLabel), findsNothing);
    expect(find.text(feedbackDiscardLabel), findsNothing);
  });

  testWidgets('a failed GitHub page keeps the status', (tester) async {
    final repository = _FakeReviewRepository();
    final urls = _FakeExternalUrls()..fails = true;
    await _pumpDetail(tester, repository, _plainId, urls: urls);

    await tester.tap(find.text(feedbackAdoptLabel));
    await tester.pumpAndSettle();

    expect(repository.statusChanges, isEmpty);
    expect(find.text('GitHub konnte nicht geöffnet werden.'), findsOneWidget);
  });

  testWidgets('discarding asks first', (tester) async {
    final repository = _FakeReviewRepository();
    await _pumpDetail(tester, repository, _unitsId);

    await tester.tap(find.text(feedbackDiscardLabel));
    await tester.pumpAndSettle();
    expect(find.text('Feedback verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(repository.statusChanges, isEmpty);

    await tester.tap(find.text(feedbackDiscardLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(feedbackDiscardLabel).last);
    await tester.pumpAndSettle();

    expect(repository.statusChanges, [(_unitsId, FeedbackStatus.discarded)]);
    expect(find.text('Verworfen'), findsOneWidget);
    expect(find.text(feedbackAdoptLabel), findsNothing);
  });

  testWidgets('a final status from another admin shows a hint', (tester) async {
    final repository = _FakeReviewRepository()
      ..statusError = const ApiException(
        statusCode: 409,
        code: 'feedback_status_final',
        message: 'final',
      );
    await _pumpDetail(tester, repository, _unitsId);

    await tester.tap(find.text(feedbackDiscardLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(feedbackDiscardLabel).last);
    await tester.pumpAndSettle();

    expect(find.text('Dieses Feedback ist schon erledigt.'), findsOneWidget);
  });

  testWidgets('finished feedback has no actions', (tester) async {
    final repository = _FakeReviewRepository()
      ..status[_plainId] = FeedbackStatus.discarded;
    await _pumpDetail(tester, repository, _plainId);

    expect(find.text('Verworfen'), findsOneWidget);
    expect(find.text(feedbackAdoptLabel), findsNothing);
    expect(find.text(feedbackDiscardLabel), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('list and detail fit at text size $scale', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _FakeReviewRepository();
      await _pumpList(tester, repository, textScale: scale, sized: false);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(_unitsText));
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text(feedbackDiscardLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

/// Texte der markierten Spans im Detail.
List<String> _markedValues(WidgetTester tester) {
  final text = tester.widget<Text>(find.byKey(const ValueKey('feedback-text')));
  final marked = <String>[];
  text.textSpan!.visitChildren((span) {
    if (span is TextSpan &&
        span.style?.decoration == TextDecoration.underline &&
        span.text != null) {
      marked.add(span.text!);
    }
    return true;
  });
  return marked;
}

Future<void> _pumpList(
  WidgetTester tester,
  FeedbackReviewRepository repository, {
  double textScale = 1,
  bool sized = true,
}) => _pump(
  tester,
  FeedbackReviewScreen(
    repository: repository,
    externalUrls: _FakeExternalUrls(),
  ),
  textScale: textScale,
  sized: sized,
);

Future<void> _pumpDetail(
  WidgetTester tester,
  FeedbackReviewRepository repository,
  String id, {
  _FakeExternalUrls? urls,
}) => _pump(
  tester,
  FeedbackDetailScreen(
    id: id,
    repository: repository,
    externalUrls: urls ?? _FakeExternalUrls(),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1,
  bool sized = true,
}) async {
  if (sized) {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeReviewRepository implements FeedbackReviewRepository {
  final lists = <FeedbackListFilter>[];
  final opened = <String>[];
  final statusChanges = <(String, FeedbackStatus)>[];
  final status = <String, FeedbackStatus>{
    _unitsId: FeedbackStatus.newEntry,
    _plainId: FeedbackStatus.seen,
  };
  bool listFails = false;
  Object? statusError;

  ApiFeedbackDetail _detail(String id) => id == _unitsId
      ? ApiFeedbackDetail(
          id: _unitsId,
          category: FeedbackCategory.bug,
          area: 'Training',
          source: FeedbackSource.app,
          client: '1.4.0 (212)',
          createdAt: DateTime.utc(2026, 12, 8, 9),
          status: status[_unitsId]!,
          email: 'anna@example.test',
          text: _unitsText,
        )
      : ApiFeedbackDetail(
          id: _plainId,
          category: FeedbackCategory.wish,
          source: FeedbackSource.mcp,
          client: 'Claude',
          createdAt: DateTime.utc(2026, 12, 7, 18),
          status: status[_plainId]!,
          email: 'ben@example.test',
          text: _plainText,
        );

  @override
  Future<ApiFeedbackList> list(FeedbackListFilter filter) async {
    lists.add(filter);
    if (listFails) throw StateError('offline');
    if (filter != FeedbackListFilter.newEntries) {
      return const ApiFeedbackList(newCount: 2, items: []);
    }
    return ApiFeedbackList(
      newCount: 2,
      items: [
        for (final id in [_unitsId, _plainId])
          ApiFeedbackSummary(
            id: id,
            category: _detail(id).category,
            area: _detail(id).area,
            source: _detail(id).source,
            client: _detail(id).client,
            createdAt: _detail(id).createdAt,
            status: _detail(id).status,
            email: _detail(id).email,
            preview: _detail(id).text,
          ),
      ],
    );
  }

  @override
  Future<ApiFeedbackDetail> detail(String id) async {
    opened.add(id);
    if (status[id] == FeedbackStatus.newEntry) status[id] = FeedbackStatus.seen;
    return _detail(id);
  }

  @override
  Future<void> setStatus(String id, FeedbackStatus status) async {
    if (statusError case final error?) throw error;
    statusChanges.add((id, status));
    this.status[id] = status;
  }
}

class _FakeExternalUrls implements ExternalUrlPlatform {
  final opened = <Uri>[];
  bool fails = false;

  @override
  Future<void> openExternalUrl(Uri url) async {
    if (fails) throw StateError('no page');
    opened.add(url);
  }
}
