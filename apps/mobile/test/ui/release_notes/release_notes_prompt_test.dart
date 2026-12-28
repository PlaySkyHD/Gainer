import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/release_notes/release_notes_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/release_notes/release_notes.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';
import 'package:gainer_mobile/ui/features/access/invitation_link_prompt.dart';
import 'package:gainer_mobile/ui/features/release_notes/release_notes_prompt.dart';

const _memberId = '20000000-0000-4000-8000-000000000002';
const _title = 'Neu in Gainer 0.3.0';

const _notes = ReleaseNotes(
  version: '0.3.0',
  sections: [
    ReleaseNotesSection(
      title: 'Neu und verbessert',
      items: ['Heatmap im Fortschritt.', 'Schnellere Suche.'],
    ),
    ReleaseNotesSection(title: 'Fehlerbehebungen', items: ['Timer läuft.']),
  ],
);

void main() {
  group('decision at start', () {
    testWidgets('an older stored version shows the sheet once', (tester) async {
      final controller = await _signedIn(tester, restored: true);
      await controller.releaseNotesSeen!.markSeen('0.2.9');
      await _pumpHome(tester, controller);

      expect(find.text(_title), findsOneWidget);
      expect(find.text('Neu und verbessert'), findsOneWidget);
      expect(find.text('Heatmap im Fortschritt.'), findsOneWidget);
      expect(find.text('Fehlerbehebungen'), findsOneWidget);
      // Open is not seen: quitting now shows it again on the next start.
      expect(await controller.releaseNotesSeen!.read(), '0.2.9');

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();

      expect(find.text(_title), findsNothing);
      expect(await controller.releaseNotesSeen!.read(), '0.3.0');
    });

    testWidgets('nothing stored after a restored start shows the sheet', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller);

      expect(find.text(_title), findsOneWidget);
    });

    testWidgets('nothing stored after a new sign-in saves silently', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: false);
      await _pumpHome(tester, controller);

      expect(find.text(_title), findsNothing);
      expect(await controller.releaseNotesSeen!.read(), '0.3.0');
    });

    testWidgets('a build without notes shows and saves nothing', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller, notes: null);

      expect(find.text(_title), findsNothing);
      expect(await controller.releaseNotesSeen!.read(), isNull);
    });

    testWidgets('an unreadable store shows nothing and stops checking', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      final store = _BrokenStore();
      controller.storeOverride = store;
      await _pumpHome(tester, controller);
      controller.receiveInvitation('link-token');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();

      expect(find.text(_title), findsNothing);
      expect(store.reads, 1);
      expect(tester.takeException(), isNull);
    });

    for (final stored in ['0.3.0', '0.10.0']) {
      testWidgets('stored $stored is not older and shows nothing', (
        tester,
      ) async {
        final controller = await _signedIn(tester, restored: true);
        await controller.releaseNotesSeen!.markSeen(stored);
        await _pumpHome(tester, controller);

        expect(find.text(_title), findsNothing);
        expect(await controller.releaseNotesSeen!.read(), stored);
      });
    }
  });

  group('reported decision', () {
    testWidgets('shown is reported while the sheet is open', (tester) async {
      final decisions = <bool>[];
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller, onDecided: decisions.add);

      expect(find.text(_title), findsOneWidget);
      expect(decisions, [true]);
    });

    testWidgets('a pending invitation leaves it open', (tester) async {
      final decisions = <bool>[];
      final controller = await _signedIn(tester, restored: true);
      controller.receiveInvitation('link-token');
      await _pumpHome(tester, controller, onDecided: decisions.add);

      expect(decisions, isEmpty);
    });

    final nothing =
        <
          String,
          ({
            bool restored,
            ReleaseNotes? notes,
            Future<void> Function(_Controller) prepare,
          })
        >{
          'missing notes': (restored: true, notes: null, prepare: (_) async {}),
          'a version already seen': (
            restored: true,
            notes: _notes,
            prepare: (controller) =>
                controller.releaseNotesSeen!.markSeen('0.3.0'),
          ),
          'silent saving': (
            restored: false,
            notes: _notes,
            prepare: (_) async {},
          ),
          'an unreadable store': (
            restored: true,
            notes: _notes,
            prepare: (controller) async =>
                controller.storeOverride = _BrokenStore(),
          ),
        };
    for (final MapEntry(key: name, value: start) in nothing.entries) {
      testWidgets('$name reports nothing shown', (tester) async {
        final decisions = <bool>[];
        final controller = await _signedIn(tester, restored: start.restored);
        await start.prepare(controller);
        await _pumpHome(
          tester,
          controller,
          notes: start.notes,
          onDecided: decisions.add,
        );

        expect(find.text(_title), findsNothing);
        expect(decisions, [false]);
      });
    }
  });

  testWidgets('an answer after the widget is gone reports nothing', (
    tester,
  ) async {
    final decisions = <bool>[];
    final notes = Completer<ReleaseNotes?>();
    final controller = await _signedIn(tester, restored: true);
    await tester.pumpWidget(
      CupertinoApp(
        home: ReleaseNotesPrompt(
          controller: controller,
          loadNotes: () => notes.future,
          onDecided: decisions.add,
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    notes.complete(null);
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(decisions, isEmpty);
  });

  group('closing', () {
    testWidgets('the close button saves the version', (tester) async {
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller);

      await tester.tap(find.bySemanticsLabel('Schließen'));
      await tester.pumpAndSettle();

      expect(find.text(_title), findsNothing);
      expect(await controller.releaseNotesSeen!.read(), '0.3.0');
    });

    testWidgets('after an account switch the sheet stays closed', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();

      unawaited(controller.logout());
      await _settleLogout(tester, controller);
      await tester.runAsync(
        () => controller.login('other@example.test', 'password'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Signed-in home'), findsOneWidget);
      expect(find.text(_title), findsNothing);
    });
  });

  group('invitation', () {
    testWidgets('a pending invitation goes first; the sheet follows', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      controller.receiveInvitation('link-token');
      await _pumpHome(tester, controller);

      expect(find.text('Einladung annehmen?'), findsOneWidget);
      expect(find.text(_title), findsNothing);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();

      expect(find.text('Einladung annehmen?'), findsNothing);
      expect(find.text(_title), findsOneWidget);
    });

    testWidgets('a link while the sheet is open replaces it unsaved', (
      tester,
    ) async {
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller);
      expect(find.text(_title), findsOneWidget);

      controller.receiveInvitation('link-token');
      await tester.pumpAndSettle();

      expect(find.text('Einladung annehmen?'), findsOneWidget);
      expect(find.text(_title), findsNothing);
      expect(await controller.releaseNotesSeen!.read(), isNull);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();

      expect(find.text(_title), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(await controller.releaseNotesSeen!.read(), '0.3.0');
      expect(tester.takeException(), isNull);
    });
  });

  group('presentation', () {
    testWidgets('title and section titles are headings, items stand alone', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final controller = await _signedIn(tester, restored: true);
      await _pumpHome(tester, controller);

      for (final heading in [
        _title,
        'Neu und verbessert',
        'Fehlerbehebungen',
      ]) {
        expect(
          tester.getSemantics(find.text(heading)),
          isSemantics(label: heading, isHeader: true),
        );
      }
      expect(find.bySemanticsLabel('Heatmap im Fortschritt.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('•')), findsNothing);
      semantics.dispose();
    });

    testWidgets('the largest text scrolls without clipping and keeps the '
        'button reachable', (tester) async {
      final controller = await _signedIn(tester, restored: true);
      final long = ReleaseNotes(
        version: '0.3.0',
        sections: [
          ReleaseNotesSection(
            title: 'Neu und verbessert',
            items: [
              for (var i = 0; i < 12; i++)
                'Punkt $i mit einer etwas längeren Beschreibung der Änderung.',
            ],
          ),
          _notes.sections.last,
        ],
      );
      await _pumpHome(tester, controller, notes: long, textScale: 3.1);

      expect(tester.takeException(), isNull);
      expect(find.text('Weiter').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Timer läuft.'),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('release-notes-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Timer läuft.').hitTestable(), findsOneWidget);
      expect(find.text('Weiter').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(await controller.releaseNotesSeen!.read(), '0.3.0');
    });
  });
}

/// Like the app: both prompts wrap the signed-in home.
Future<void> _pumpHome(
  WidgetTester tester,
  MobileAuthController controller, {
  ReleaseNotes? notes = _notes,
  double textScale = 1,
  ValueChanged<bool>? onDecided,
}) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => controller.account == null
            ? AuthScreen(controller: controller)
            : InvitationLinkPrompt(
                controller: controller,
                child: ReleaseNotesPrompt(
                  controller: controller,
                  loadNotes: () async => notes,
                  onDecided: onDecided,
                  child: const CupertinoPageScaffold(
                    child: Center(child: Text('Signed-in home')),
                  ),
                ),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Closing the account's local databases finishes outside the fake clock.
Future<void> _settleLogout(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  for (
    var i = 0;
    i < 50 && controller.state != MobileAuthState.signedOut;
    i++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<_Controller> _signedIn(
  WidgetTester tester, {
  required bool restored,
}) async {
  final controller = _Controller(restored: restored);
  addTearDown(controller.dispose);
  // Keeps the foreground sync scheduler from starting network requests.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  await controller.login('member@example.test', 'password');
  expect(controller.state, MobileAuthState.signedIn);
  return controller;
}

/// The restored-at-startup flag itself is covered in
/// mobile_auth_controller_test.dart; here it is set per scenario.
class _Controller extends MobileAuthController {
  _Controller({required this.restored})
    : super(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
        apiFactory: _SignInApi.new,
        secureSessions: _MemorySecureSession(),
        nativeFeatures: _QuietNativeFeatures(),
        accountDatabaseFactory: (_) async =>
            LocalDatabase(NativeDatabase.memory()),
        installationDatabaseFactory: () async =>
            LocalDatabase(NativeDatabase.memory()),
      );

  bool restored;
  ReleaseNotesSeenStore? storeOverride;

  @override
  bool get restoredAccountAtStartup => restored;

  @override
  ReleaseNotesSeenStore? get releaseNotesSeen =>
      storeOverride ?? super.releaseNotesSeen;

  @override
  Future<void> login(String email, String password) async {
    await super.login(email, password);
    // A later sign-in in the same session is never a restored start.
    if (email != 'member@example.test') restored = false;
  }
}

class _BrokenStore implements ReleaseNotesSeenStore {
  int reads = 0;

  @override
  Future<String?> read() async {
    reads++;
    throw StateError('database closed');
  }

  @override
  Future<void> markSeen(String version) async {}
}

class _SignInApi extends ApiClient {
  _SignInApi(ApiConfiguration configuration)
    : super(configuration: configuration);

  @override
  void clearTokens() {}

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async =>
      const ApiTokenResponse(
        accessToken: 'access',
        expiresIn: 900,
        refreshToken: 'refresh',
      );

  @override
  Future<ApiSession?> getSession() async => const ApiSession(
    userId: _memberId,
    email: 'member@example.test',
    isAccountOperator: false,
  );

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  Future<void> logout() async {}
}

class _MemorySecureSession implements SecureSessionPlatform {
  Uint8List? value;

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => value = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => value;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async =>
      value = Uint8List.fromList(checkpoint);
}

class _QuietNativeFeatures extends PigeonNativeFeaturesPlatform {
  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {}

  @override
  Future<void> endAll() async {}
}
