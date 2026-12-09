import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/feedback/feedback_repository.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/feedback/feedback.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/feedback/feedback_screen.dart';

final _send = find.byKey(const ValueKey('feedback-send'));
final _text = find.byKey(const ValueKey('feedback-text'));
final _dictate = find.byKey(const ValueKey('feedback-dictation'));

void main() {
  testWidgets('Senden needs a category and a non-blank text', (tester) async {
    final repository = _FakeRepository();
    await _pumpForm(tester, repository);

    expect(find.text(feedbackPlaceholder), findsOneWidget);
    expect(find.text(feedbackFootnote), findsOneWidget);
    expect(find.text('0 / 2000'), findsOneWidget);
    expect(_sendEnabled(tester), isFalse);

    await tester.enterText(_text, '   ');
    await tester.pump();
    await tester.tap(find.text('Fehler'));
    await tester.pumpAndSettle();
    expect(_sendEnabled(tester), isFalse);

    await tester.enterText(_text, 'Die App stürzt ab.');
    await tester.pump();
    expect(_sendEnabled(tester), isTrue);
    expect(find.text('18 / 2000'), findsOneWidget);
  });

  testWidgets('too long text stays and only blocks sending', (tester) async {
    await _pumpForm(tester, _FakeRepository());
    await _chooseCategory(tester);

    await tester.enterText(_text, 'a' * 2001);
    await tester.pump();

    expect(
      tester.widget<CupertinoTextField>(_text).controller!.text,
      hasLength(2001),
    );
    expect(find.text('2001 / 2000, bitte kürzen'), findsOneWidget);
    expect(_sendEnabled(tester), isFalse);

    await tester.enterText(_text, 'a' * 2000);
    await tester.pump();

    expect(find.text('2000 / 2000'), findsOneWidget);
    expect(_sendEnabled(tester), isTrue);

    await tester.enterText(_text, '${'a' * 2000}\n\n');
    await tester.pump();

    expect(find.text('2000 / 2000'), findsOneWidget);
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('counts an emoji as two like the server', (tester) async {
    await _pumpForm(tester, _FakeRepository());
    await _chooseCategory(tester);

    await tester.enterText(_text, '${'a' * 1999}😀');
    await tester.pump();

    expect(find.text('2001 / 2000, bitte kürzen'), findsOneWidget);
    expect(_sendEnabled(tester), isFalse);

    await tester.enterText(_text, '${'a' * 1998}😀');
    await tester.pump();

    expect(find.text('2000 / 2000'), findsOneWidget);
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('sends category, area and text, thanks and returns', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pumpForm(tester, repository, pushed: true);

    await tester.tap(find.text('Wunsch'));
    await tester.tap(find.byKey(const ValueKey('feedback-area')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Training').last);
    await tester.pumpAndSettle();
    await tester.enterText(_text, '  Bitte eine Pause-Taste.  ');
    await tester.pump();
    await tester.tap(_send);
    await tester.pump();

    expect(repository.calls, [
      (FeedbackCategory.wish, 'Training', 'Bitte eine Pause-Taste.'),
    ]);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(feedbackSentMessage), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(FeedbackScreen), findsNothing);
    expect(find.text('Mehr'), findsOneWidget);
  });

  testWidgets('a failed send keeps the text, shows a hint and sends once', (
    tester,
  ) async {
    final gate = Completer<FeedbackSubmitResult>();
    final repository = _FakeRepository(result: () => gate.future);
    await _pumpForm(tester, repository);

    await tester.tap(find.text('Frage'));
    await tester.enterText(_text, 'Wie exportiere ich?');
    await tester.pump();
    await tester.tap(_send);
    await tester.tap(_send, warnIfMissed: false);
    await tester.pump();
    expect(_sendEnabled(tester), isFalse);
    expect(repository.calls, hasLength(1));

    gate.complete(FeedbackSubmitResult.offline);
    await tester.pumpAndSettle();

    expect(repository.calls, hasLength(1));
    expect(
      find.text(
        'Keine Verbindung. Dein Text bleibt stehen, sende ihn später erneut.',
      ),
      findsOneWidget,
    );
    expect(find.text('Wie exportiere ich?'), findsOneWidget);
    expect(find.byType(FeedbackScreen), findsOneWidget);
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('rate limit and server errors show a hint and keep the text', (
    tester,
  ) async {
    final results = [
      FeedbackSubmitResult.rateLimited,
      FeedbackSubmitResult.failed,
    ];
    final repository = _FakeRepository(result: () async => results.removeAt(0));
    await _pumpForm(tester, repository);
    await tester.tap(find.text('Fehler'));
    await tester.enterText(_text, 'Absturz');
    await tester.pump();

    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(
      find.text('Heute schon 10 Rückmeldungen gesendet, bitte morgen erneut.'),
      findsOneWidget,
    );

    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Feedback konnte nicht gesendet werden. Versuche es später erneut.',
      ),
      findsOneWidget,
    );
    expect(find.text('Absturz'), findsOneWidget);
  });

  testWidgets('offline account disables Senden and explains why', (
    tester,
  ) async {
    await _pumpForm(tester, _FakeRepository(online: false));
    await tester.tap(find.text('Fehler'));
    await tester.enterText(_text, 'Absturz');
    await tester.pump();

    expect(_sendEnabled(tester), isFalse);
    expect(find.text(feedbackOnlineRequired), findsOneWidget);
  });

  testWidgets('dictation fills the text live and Senden sends the final text', (
    tester,
  ) async {
    final dictation = _ScriptedDictation();
    final repository = _FakeRepository();
    await _pumpForm(tester, repository, dictation: dictation);
    await tester.tap(find.text('Fehler'));
    await tester.enterText(_text, 'Beim Start:');
    await tester.pump();

    await tester.tap(_dictate);
    await tester.pump();
    expect(find.text('Fertig'), findsOneWidget);
    dictation.transcript = 'Die App hängt';
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Beim Start: Die App hängt'), findsOneWidget);

    dictation.onStop = () =>
        dictation.transcript = 'Die App hängt im Ladebildschirm.';
    await tester.tap(_send);
    await tester.pump();
    expect(dictation.stopped, isTrue);
    expect(repository.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(repository.calls, [
      (
        FeedbackCategory.bug,
        null,
        'Beim Start: Die App hängt im Ladebildschirm.',
      ),
    ]);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('the field is locked while the dictation starts', (tester) async {
    final dictation = _ScriptedDictation()..startGate = Completer<void>();
    await _pumpForm(tester, _FakeRepository(), dictation: dictation);

    await tester.tap(_dictate);
    await tester.pump();

    expect(tester.widget<CupertinoTextField>(_text).readOnly, isTrue);
    dictation.startGate!.complete();
    await tester.pump();
    expect(tester.widget<CupertinoTextField>(_text).readOnly, isTrue);
  });

  testWidgets('Fertig ends the dictation', (tester) async {
    final dictation = _ScriptedDictation();
    await _pumpForm(tester, _FakeRepository(), dictation: dictation);

    await tester.tap(_dictate);
    await tester.pump();
    // Während des Zuhörens ist das Feld gesperrt, damit Tippen nicht vom
    // nächsten Transkript überschrieben wird.
    expect(tester.widget<CupertinoTextField>(_text).readOnly, isTrue);
    await tester.tap(find.text('Fertig'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(dictation.stopped, isTrue);
    expect(find.text('Diktieren'), findsOneWidget);
    expect(tester.widget<CupertinoTextField>(_text).readOnly, isFalse);
  });

  testWidgets('denied dictation shows the settings hint', (tester) async {
    await _pumpForm(
      tester,
      _FakeRepository(),
      dictation: _ScriptedDictation(startStatus: DictationStatus.denied),
    );

    await tester.tap(_dictate);
    await tester.pump();

    expect(
      find.text(
        'Erlaube Mikrofon und Spracherkennung in den iOS-Einstellungen, um zu diktieren.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('without a dictation platform there is no Diktieren button', (
    tester,
  ) async {
    await _pumpForm(tester, _FakeRepository());

    expect(_dictate, findsNothing);
    expect(find.text('Diktieren'), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('form fits at text size $scale', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dictation = _ScriptedDictation(
        startStatus: DictationStatus.unavailable,
      );
      await _pumpForm(
        tester,
        _FakeRepository(),
        dictation: dictation,
        textScale: scale,
        sized: false,
      );
      await tester.tap(find.text('Fehler'));
      await tester.enterText(_text, 'Absturz ' * 40);
      await tester.pump();
      await _scrollToEnd(tester);
      await tester.ensureVisible(_dictate);
      await tester.pumpAndSettle();
      await tester.tap(_dictate);
      await tester.pumpAndSettle();
      await _scrollToEnd(tester);

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Diktat auf dem Gerät'), findsOneWidget);
      expect(_send, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

/// Springt ans Ende der Seite; Ziehen träfe das mehrzeilige Textfeld.
Future<void> _scrollToEnd(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }
}

bool _sendEnabled(WidgetTester tester) =>
    tester.widget<GainerPillButton>(_send).onPressed != null;

Future<void> _pumpForm(
  WidgetTester tester,
  FeedbackRepository repository, {
  DictationPlatform? dictation,
  bool pushed = false,
  double textScale = 1,
  bool sized = true,
}) async {
  if (sized) {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  Widget form() => FeedbackScreen(repository: repository, dictation: dictation);
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: pushed
          ? Builder(
              builder: (context) => CupertinoPageScaffold(
                child: Center(
                  child: CupertinoButton(
                    onPressed: () => Navigator.of(context)
                        .push(CupertinoPageRoute<void>(builder: (_) => form())),
                    child: const Text('Mehr'),
                  ),
                ),
              ),
            )
          : form(),
    ),
  );
  if (pushed) {
    await tester.tap(find.text('Mehr'));
  }
  await tester.pumpAndSettle();
}

class _FakeRepository implements FeedbackRepository {
  _FakeRepository({
    this.online = true,
    Future<FeedbackSubmitResult> Function()? result,
  }) : _result = result ?? (() async => FeedbackSubmitResult.sent);

  final Future<FeedbackSubmitResult> Function() _result;
  final calls = <(FeedbackCategory, String?, String)>[];

  @override
  final bool online;

  @override
  Future<FeedbackSubmitResult> submit({
    required FeedbackCategory category,
    required String text,
    String? area,
  }) {
    calls.add((category, area, text));
    return _result();
  }
}

class _ScriptedDictation implements DictationPlatform {
  _ScriptedDictation({this.startStatus = DictationStatus.listening});

  final DictationStatus startStatus;
  DictationStatus status = DictationStatus.idle;
  String transcript = '';
  bool stopped = false;
  void Function()? onStop;
  Completer<void>? startGate;

  @override
  Future<DictationState> startDictation({required String localeId}) async {
    await startGate?.future;
    status = startStatus;
    return _state;
  }

  @override
  Future<DictationState> readDictation() async => _state;

  @override
  Future<void> stopDictation() async {
    stopped = true;
    onStop?.call();
    status = DictationStatus.finished;
  }

  @override
  Future<void> cancelDictation() async => status = DictationStatus.idle;

  DictationState get _state =>
      DictationState(status: status, transcript: transcript);
}

Future<void> _chooseCategory(WidgetTester tester) async {
  await tester.tap(find.text('Fehler'));
  await tester.pump();
}
