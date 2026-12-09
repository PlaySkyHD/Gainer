import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/models/api/feedback_api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/account_operator_screen.dart';
import 'package:gainer_mobile/ui/features/access/feedback_review_screen.dart';

const _operatorId = '10000000-0000-4000-8000-000000000001';
const _memberId = '20000000-0000-4000-8000-000000000002';
const _pendingId = '30000000-0000-4000-8000-000000000003';
const _formerId = '40000000-0000-4000-8000-000000000004';
const _deleteLabel = 'Endgültig löschen …';
const _deleteWarning =
    'Alle Daten dieses Kontos werden gelöscht und lassen sich nicht wiederherstellen. Sicherungen enthalten sie noch bis zu 12 Monate.';
const _inviteLink = 'https://api.example.test/accept-invitation#token=abc123';

final _configuration = MobileAppConfiguration(
  api: Uri.parse('https://api.example.test'),
);

void main() {
  _roleTests();
  group('deleting deactivated accounts', _deleteTests);

  testWidgets('signed-out operator screen reports accounts as unavailable', (
    tester,
  ) async {
    _useTallView(tester);
    final controller = MobileAuthController(configuration: _configuration);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: AccountOperatorScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kontoverwaltung'), findsWidgets);
    expect(
      find.text(
        'Konten konnten nicht geladen werden. Prüfe deine Verbindung und Rolle.',
      ),
      findsOneWidget,
    );
    expect(find.byType(CupertinoSwitch), findsNothing);
    expect(find.text('Liste aktualisieren'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('feedback row shows new entries and opens the list', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()..newFeedback = 3;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);

    final row = find.byKey(const ValueKey('account-operator-feedback'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('3 neu')),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(FeedbackReviewScreen), findsOneWidget);
    expect(find.text('Neu 3'), findsOneWidget);
    expect(find.text(feedbackEmptyMessage), findsOneWidget);
    expect(directory.feedbackLists, ['new', 'new']);
  });

  testWidgets('account list shows status and never toggles the own account', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);

    expect(find.text('operator@example.test'), findsOneWidget);
    expect(find.text('member@example.test'), findsOneWidget);
    expect(find.text('Admin · Aktiv'), findsOneWidget);
    expect(find.text('Aktiv'), findsOneWidget);
    // Graphit: Schalter sind `GainerSwitch` (Umkehrung, kein Signal).
    final switches = tester
        .widgetList<GainerSwitch>(find.byType(GainerSwitch))
        .toList();
    expect(switches, hasLength(2));
    expect(switches.first.onChanged, isNull);
    expect(switches.last.onChanged, isNotNull);
    expect(find.byType(CupertinoSwitch), findsNWidgets(2));

    // Deaktivieren sperrt jemanden aus: erst nach roter Rückfrage.
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    expect(find.text('member@example.test deaktivieren?'), findsOneWidget);
    expect(directory.statusChanges, isEmpty);
    await tester.tap(find.text('Deaktivieren'));
    await tester.pumpAndSettle();

    expect(directory.statusChanges, [(_memberId, false)]);
    expect(find.text('Deaktiviert'), findsOneWidget);
    expect(find.text('Admin · Aktiv'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling the deactivation keeps the account active', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(directory.statusChanges, isEmpty);
    expect(find.text('Aktiv'), findsOneWidget);
  });

  testWidgets('failed status change keeps the account state and shows error', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()..statusFails = true;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deaktivieren'));
    await tester.pumpAndSettle();

    expect(
      find.text('Der Kontostatus konnte nicht geändert werden.'),
      findsOneWidget,
    );
    expect(directory.statusChanges, isEmpty);
    expect(find.text('Deaktiviert'), findsNothing);
    expect(find.text('Aktiv'), findsOneWidget);
  });

  testWidgets('invitation is issued for a trimmed address and copied', (
    tester,
  ) async {
    _useTallView(tester);
    final clipboard = _ClipboardRecorder()..install();
    addTearDown(clipboard.uninstall);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.enterText(
      find.byType(CupertinoTextField),
      '  new.member@example.test  ',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(directory.invitationEmails, ['new.member@example.test']);
    expect(find.text(_inviteLink), findsOneWidget);
    expect(find.textContaining('Gültig bis'), findsOneWidget);
    expect(
      find.text(
        'Diesen Link einmalig sicher an die Person weitergeben. Auf dem iPhone öffnet er Gainer direkt.',
      ),
      findsOneWidget,
    );
    expect(directory.listCalls, 2);
    // Das Erstellen selbst bestätigt sich spürbar und hörbar.
    expect(clipboard.haptics, ['HapticFeedbackType.lightImpact']);
    expect(tester.takeAnnouncements().single.message, 'Einladung erstellt');
    clipboard.haptics.clear();

    await tester.tap(find.text('Einladungslink kopieren'));
    await tester.pump();
    expect(clipboard.text, _inviteLink);
    // Sichtbare, spürbare und angesagte Bestätigung statt stillem Kopieren.
    expect(find.text('Kopiert'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);
    expect(clipboard.haptics, ['HapticFeedbackType.lightImpact']);
    expect(tester.takeAnnouncements().single.message, 'Kopiert');
    await tester.pump(gainerCopyStatusDuration);
    expect(find.text('Kopiert'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a status change locks the invitation without its spinner', (
    tester,
  ) async {
    _useTallView(tester);
    final gate = Completer<void>();
    final directory = _OperatorDirectory()..statusGate = gate;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deaktivieren'));
    await tester.pump();

    final locked = tester.widget<CupertinoButton>(
      find.widgetWithText(CupertinoButton, 'Einladung erstellen'),
    );
    expect(locked.onPressed, isNull);
    expect(find.bySemanticsLabel('Einladung erstellen, lädt'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(directory.statusChanges, [(_memberId, false)]);
  });

  testWidgets('invitation button is disabled until the request completes', (
    tester,
  ) async {
    _useTallView(tester);
    final gate = Completer<void>();
    final directory = _OperatorDirectory()..createGate = gate;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.enterText(
      find.byType(CupertinoTextField),
      'pending@example.test',
    );
    await tester.tap(find.text('Einladung erstellen'));
    await tester.pump();

    final pending = tester.widget<CupertinoButton>(
      find.widgetWithText(CupertinoButton, 'Einladung erstellen'),
    );
    expect(pending.onPressed, isNull);
    // Der Knopf zeigt, dass gearbeitet wird.
    expect(find.bySemanticsLabel('Einladung erstellen, lädt'), findsOneWidget);
    expect(find.text(_inviteLink), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    final ready = tester.widget<CupertinoButton>(
      find.widgetWithText(CupertinoButton, 'Einladung erstellen'),
    );
    expect(ready.onPressed, isNotNull);
    expect(find.text(_inviteLink), findsOneWidget);
  });

  testWidgets('a double tap issues only one invitation', (tester) async {
    _useTallView(tester);
    final gate = Completer<void>();
    final directory = _OperatorDirectory()..createGate = gate;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.enterText(
      find.byType(CupertinoTextField),
      'double@example.test',
    );
    await tester.tap(find.text('Einladung erstellen'));
    await tester.tap(find.text('Einladung erstellen'), warnIfMissed: false);
    gate.complete();
    await tester.pumpAndSettle();

    expect(directory.invitationEmails, ['double@example.test']);
  });

  testWidgets('empty invitation address is rejected without a request', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('Einladung erstellen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Gib die E-Mail-Adresse des neuen Kontos ein.'),
      findsOneWidget,
    );
    expect(directory.invitationEmails, isEmpty);
    expect(find.textContaining('accept-invitation'), findsNothing);
  });

  testWidgets('failed invitation keeps the address and shows a safe error', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()..createFails = true;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.enterText(
      find.byType(CupertinoTextField),
      'retry@example.test',
    );
    await tester.tap(find.text('Einladung erstellen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Die Einladung konnte nicht erstellt werden.'),
      findsOneWidget,
    );
    expect(find.textContaining('accept-invitation'), findsNothing);
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField))
          .controller!
          .text,
      'retry@example.test',
    );
    expect(directory.invitationEmails, ['retry@example.test']);
  });

  testWidgets('failed account load can be retried from the refresh button', (
    tester,
  ) async {
    _useTallView(tester);
    final platform = _ClipboardRecorder()..install();
    addTearDown(platform.uninstall);
    final directory = _OperatorDirectory()..listFailures = 1;
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    // Ein Ladefehler beim Öffnen ist keine eigene Aktion: keine Fehler-Haptik.
    expect(platform.haptics, isEmpty);
    expect(
      find.text(
        'Konten konnten nicht geladen werden. Prüfe deine Verbindung und Rolle.',
      ),
      findsOneWidget,
    );
    expect(find.text('member@example.test'), findsNothing);

    await tester.tap(find.text('Liste aktualisieren'));
    await tester.pumpAndSettle();

    expect(directory.listCalls, 2);
    expect(find.text('member@example.test'), findsOneWidget);
    expect(
      find.text(
        'Konten konnten nicht geladen werden. Prüfe deine Verbindung und Rolle.',
      ),
      findsNothing,
    );
  });
}

void _roleTests() {
  testWidgets('pending accounts show their status but no switch or role', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      ..accounts.add(
        const ApiAccountSummary(
          accountId: _pendingId,
          email: 'pending@example.test',
          isActive: false,
          status: ApiAccountStatus.pending,
        ),
      );
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);

    expect(find.text('Ausstehend'), findsOneWidget);
    expect(find.byType(GainerSwitch), findsNWidgets(2));
    await tester.tap(find.text('pending@example.test'));
    await tester.pumpAndSettle();
    expect(find.text('Zum Admin machen'), findsNothing);
  });

  testWidgets('accounts waiting for deletion show the mark and reason', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      ..accounts.addAll([
        ApiAccountSummary(
          accountId: _formerId,
          email: 'former@example.test',
          isActive: false,
          status: ApiAccountStatus.deactivated,
          deletionRequestedAt: DateTime.utc(2026, 12, 5, 8, 30),
          deletionRequestReason: ApiDeletionRequestReason.consentWithdrawn,
        ),
        ApiAccountSummary(
          accountId: _pendingId,
          email: 'leaving@example.test',
          isActive: false,
          status: ApiAccountStatus.deactivated,
          deletionRequestedAt: DateTime.utc(2026, 12, 5, 9),
          deletionRequestReason: ApiDeletionRequestReason.deletionRequested,
        ),
      ]);
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);

    expect(
      find.text(
        'Deaktiviert · $deletionRequestedLabel · '
        '$deletionReasonConsentWithdrawn',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Deaktiviert · $deletionRequestedLabel · $deletionReasonOwnRequest',
      ),
      findsOneWidget,
    );
    // Konten ohne Anforderung tragen kein Merkmal.
    expect(find.text('Aktiv'), findsOneWidget);
    expect(find.textContaining(deletionRequestedLabel), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin rights are granted from the context sheet', (
    tester,
  ) async {
    _useTallView(tester);
    final platform = _ClipboardRecorder()..install();
    addTearDown(platform.uninstall);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('member@example.test'));
    await tester.pumpAndSettle();
    expect(find.text('Adminrechte entziehen'), findsNothing);
    await tester.tap(find.text('Zum Admin machen'));
    await tester.pumpAndSettle();

    expect(directory.roleChanges, [(_memberId, true)]);
    expect(find.text('Admin · Aktiv'), findsNWidgets(2));
    expect(
      tester.takeAnnouncements().map((item) => item.message),
      contains('Adminrechte vergeben'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('revoking admin rights asks first and can be cancelled', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory().._promoteMember();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('member@example.test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adminrechte entziehen'));
    await tester.pumpAndSettle();
    expect(
      find.text('Adminrechte von member@example.test entziehen?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(directory.roleChanges, isEmpty);

    await tester.tap(find.text('member@example.test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adminrechte entziehen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entziehen'));
    await tester.pumpAndSettle();

    expect(directory.roleChanges, [(_memberId, false)]);
    expect(find.text('Admin · Aktiv'), findsOneWidget);
    expect(find.text('Aktiv'), findsOneWidget);
  });

  testWidgets('the only active admin cannot give up their rights', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory();
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('operator@example.test'));
    await tester.pumpAndSettle();

    expect(find.text('Adminrechte abgeben'), findsOneWidget);
    expect(
      find.text('Es muss mindestens ein aktiver Admin bleiben.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Adminrechte abgeben'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Adminrechte abgeben?'), findsNothing);
    expect(directory.roleChanges, isEmpty);
  });

  testWidgets('a refused revocation explains the last-admin rule', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      .._promoteMember()
      ..roleFailure = 'last_account_operator';
    final controller = await _signedInOperator(tester, directory);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('member@example.test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adminrechte entziehen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entziehen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Es muss mindestens ein aktiver Admin bleiben.'),
      findsOneWidget,
    );
    expect(find.text('Admin · Aktiv'), findsNWidgets(2));
  });

  testWidgets('losing the role closes an open sheet and the screen', (
    tester,
  ) async {
    _useTallView(tester);
    final controller = await _signedInOperator(tester, _OperatorDirectory());
    await _pumpPushedScreen(tester, controller);
    await tester.tap(find.text('member@example.test'));
    await tester.pumpAndSettle();
    expect(find.text('Zum Admin machen'), findsOneWidget);

    // Another admin revoked the role; the foreground refresh reports it.
    controller.account!.accountOperator.value = false;
    await tester.pumpAndSettle();

    expect(find.text('Zum Admin machen'), findsNothing);
    expect(find.byType(AccountOperatorScreen), findsNothing);
    expect(find.text('Öffnen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('giving up the own rights closes the account management', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory().._promoteMember();
    final controller = await _signedInOperator(tester, directory);

    await _pumpPushedScreen(tester, controller);
    await tester.tap(find.text('operator@example.test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adminrechte abgeben'));
    await tester.pumpAndSettle();
    expect(find.text('Adminrechte abgeben?'), findsOneWidget);
    await tester.tap(find.text('Abgeben'));
    await tester.pumpAndSettle();

    expect(directory.roleChanges, [(_operatorId, false)]);
    expect(controller.account?.accountOperator.value, isFalse);
    expect(find.byType(AccountOperatorScreen), findsNothing);
    expect(find.text('Öffnen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _deleteTests() {
  testWidgets('only a deactivated foreign account offers deletion', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      ..accounts.add(
        const ApiAccountSummary(
          accountId: _pendingId,
          email: 'pending@example.test',
          isActive: false,
          status: ApiAccountStatus.pending,
        ),
      )
      .._addFormer();
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    for (final email in [
      'operator@example.test',
      'member@example.test',
      'pending@example.test',
    ]) {
      await tester.tap(find.text(email));
      await tester.pumpAndSettle();
      expect(find.text(_deleteLabel), findsNothing, reason: email);
      await _dismissSheet(tester);
    }

    await tester.tap(find.text('former@example.test'));
    await tester.pumpAndSettle();
    expect(find.text(_deleteLabel), findsOneWidget);
    expect(find.text('Online erforderlich'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling keeps the account; confirming removes the row', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory().._addFormer();
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    await _openDeleteDialog(tester);
    expect(find.text('Konto endgültig löschen?'), findsOneWidget);
    expect(
      find.textContaining('former@example.test\n\n$_deleteWarning'),
      findsOneWidget,
    );
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(directory.deletions, isEmpty);
    expect(find.text('former@example.test'), findsOneWidget);

    await _openDeleteDialog(tester);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(directory.deletions, [_formerId]);
    expect(find.text('former@example.test'), findsNothing);
    expect(
      tester.takeAnnouncements().map((item) => item.message),
      contains('Konto gelöscht'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a running deletion shows progress and locks the rows', (
    tester,
  ) async {
    _useTallView(tester);
    final gate = Completer<void>();
    final directory = _OperatorDirectory()
      .._addFormer()
      ..deleteGate = gate;
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    await _openDeleteDialog(tester);
    await tester.tap(find.text('Löschen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey('account-deleting')), findsOneWidget);
    expect(find.text('Wird gelöscht …'), findsOneWidget);
    for (final gainerSwitch in tester.widgetList<GainerSwitch>(
      find.byType(GainerSwitch),
    )) {
      expect(gainerSwitch.onChanged, isNull);
    }
    await tester.tap(find.text('member@example.test'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Zum Admin machen'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('former@example.test'), findsNothing);
    expect(find.byKey(const ValueKey('account-deleting')), findsNothing);
  });

  testWidgets('a failed deletion keeps the row and retries on request', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      .._addFormer()
      ..deleteError = const ApiException(
        statusCode: 500,
        code: 'server_error',
        message: 'failed',
      );
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    await _openDeleteDialog(tester);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(find.text('former@example.test'), findsOneWidget);
    expect(
      find.text('Das Konto konnte nicht gelöscht werden.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
    expect(directory.deletions, isEmpty);

    directory.deleteError = null;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();

    expect(directory.deletions, [_formerId]);
    expect(find.text('former@example.test'), findsNothing);
    expect(find.text('Erneut versuchen'), findsNothing);
  });

  testWidgets('an account another admin already deleted leaves the list', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      .._addFormer()
      ..deleteError = const ApiException(
        statusCode: 404,
        code: 'not_found',
        message: 'gone',
      );
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    await _openDeleteDialog(tester);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(find.text('former@example.test'), findsNothing);
    expect(find.text('Erneut versuchen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a connection the action is disabled and explained', (
    tester,
  ) async {
    _useTallView(tester);
    final directory = _OperatorDirectory()
      .._addFormer()
      ..deleteError = const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    final controller = await _signedInOperator(tester, directory);
    await _pumpScreen(tester, controller);

    await _openDeleteDialog(tester);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(
      find.text('Online erforderlich. Prüfe deine Verbindung.'),
      findsOneWidget,
    );

    await tester.tap(find.text('former@example.test'));
    await tester.pumpAndSettle();
    expect(find.text('Online erforderlich'), findsOneWidget);
    await tester.tap(find.text(_deleteLabel));
    await tester.pumpAndSettle();
    expect(find.text('Konto endgültig löschen?'), findsNothing);
    await _dismissSheet(tester);

    // Wieder online: Ein erfolgreicher Abruf gibt die Aktion frei.
    directory.deleteError = null;
    await tester.tap(find.text('Liste aktualisieren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('former@example.test'));
    await tester.pumpAndSettle();
    expect(find.text('Online erforderlich'), findsNothing);
    expect(directory.deletions, isEmpty);
  });

  for (final textScale in [1.3, 2.0]) {
    testWidgets('delete error and retry fit at text size $textScale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final directory = _OperatorDirectory()
        .._addFormer()
        ..deleteError = const ApiException(
          statusCode: null,
          code: 'network_error',
          message: 'offline',
        );
      final controller = await _signedInOperator(tester, directory);
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: AccountOperatorScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      // Das Textfeld hat ein eigenes, waagerechtes Scrollable.
      final scrollable = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first;

      Future<void> reveal(Finder target) async {
        await tester.scrollUntilVisible(target, 100, scrollable: scrollable);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
      }

      final row = find.text('former@example.test');
      await reveal(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_deleteLabel));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();

      for (final target in [
        row,
        find.text('Online erforderlich. Prüfe deine Verbindung.'),
        find.text('Erneut versuchen'),
      ]) {
        await reveal(target);
      }
      expect(tester.takeException(), isNull);

      await reveal(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Online erforderlich'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _openDeleteDialog(WidgetTester tester) async {
  await tester.tap(find.text('former@example.test'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(_deleteLabel));
  await tester.pumpAndSettle();
}

/// Schließt ein offenes Aktions-Sheet über die Abdeckung.
Future<void> _dismissSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpScreen(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      home: AccountOperatorScreen(controller: controller),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the screen from a home route, as „Mehr“ does, so it can close.
Future<void> _pumpPushedScreen(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      home: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => AccountOperatorScreen(controller: controller),
            ),
          ),
          child: const Text('Öffnen'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

Future<MobileAuthController> _signedInOperator(
  WidgetTester tester,
  _OperatorDirectory directory,
) async {
  final controller = MobileAuthController(
    configuration: _configuration,
    apiFactory: (configuration) => _OperatorApi(configuration, directory),
    secureSessions: _MemorySecureSession(),
    nativeFeatures: _QuietNativeFeatures(),
    accountDatabaseFactory: (_) async => LocalDatabase(NativeDatabase.memory()),
    installationDatabaseFactory: () async =>
        LocalDatabase(NativeDatabase.memory()),
  );
  addTearDown(controller.dispose);
  // Inactive (unlike paused) keeps frames running but stops the foreground
  // sync scheduler from starting a sync with network requests in this test.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  await controller.login('operator@example.test', 'password');
  expect(controller.state, MobileAuthState.signedIn);
  expect(controller.account?.session.isAccountOperator, isTrue);
  return controller;
}

class _OperatorDirectory {
  final List<ApiAccountSummary> accounts = [
    const ApiAccountSummary(
      accountId: _operatorId,
      email: 'operator@example.test',
      isActive: true,
      isAccountOperator: true,
    ),
    const ApiAccountSummary(
      accountId: _memberId,
      email: 'member@example.test',
      isActive: true,
    ),
  ];
  final invitationEmails = <String>[];
  final statusChanges = <(String, bool)>[];
  final roleChanges = <(String, bool)>[];
  int listCalls = 0;
  int listFailures = 0;
  bool createFails = false;
  bool statusFails = false;
  String? roleFailure;
  Completer<void>? createGate;
  Completer<void>? statusGate;
  final deletions = <String>[];
  Completer<void>? deleteGate;
  Object? deleteError;
  int newFeedback = 0;
  final feedbackLists = <String>[];
}

extension on _OperatorDirectory {
  void _addFormer() => accounts.add(
    const ApiAccountSummary(
      accountId: _formerId,
      email: 'former@example.test',
      isActive: false,
      status: ApiAccountStatus.deactivated,
    ),
  );

  void _promoteMember() {
    accounts[1] = const ApiAccountSummary(
      accountId: _memberId,
      email: 'member@example.test',
      isActive: true,
      isAccountOperator: true,
    );
  }
}

class _OperatorApi extends ApiClient {
  _OperatorApi(ApiConfiguration configuration, this.directory)
    : super(configuration: configuration);

  final _OperatorDirectory directory;

  @override
  void clearTokens() {}

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async =>
      const ApiTokenResponse(
        accessToken: 'access',
        expiresIn: 900,
        refreshToken: 'refresh',
      );

  /// Die Rolle folgt der Liste, wie auf dem Server.
  @override
  Future<ApiSession?> getSession() async => ApiSession(
    userId: _operatorId,
    email: 'operator@example.test',
    isAccountOperator: directory.accounts
        .firstWhere((account) => account.accountId == _operatorId)
        .isAccountOperator,
  );

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  Future<void> logout() async {}

  @override
  Future<List<ApiAccountSummary>> listAccounts() async {
    directory.listCalls++;
    if (directory.listFailures > 0) {
      directory.listFailures--;
      throw const ApiException(
        statusCode: 500,
        code: 'server_error',
        message: 'failed',
      );
    }
    return List.unmodifiable(directory.accounts);
  }

  @override
  Future<ApiInvitation> createInvitation(String email) async {
    directory.invitationEmails.add(email);
    await directory.createGate?.future;
    if (directory.createFails) {
      throw const ApiException(
        statusCode: 500,
        code: 'server_error',
        message: 'failed',
      );
    }
    return ApiInvitation(
      activationPath: '/accept-invitation#token=abc123',
      expiresAt: DateTime.utc(2026, 10, 20, 12),
    );
  }

  @override
  Future<void> setAccountStatus(String accountId, bool isActive) async {
    await directory.statusGate?.future;
    if (directory.statusFails) {
      throw const ApiException(
        statusCode: 500,
        code: 'server_error',
        message: 'failed',
      );
    }
    directory.statusChanges.add((accountId, isActive));
    final index = directory.accounts.indexWhere(
      (account) => account.accountId == accountId,
    );
    final current = directory.accounts[index];
    directory.accounts[index] = ApiAccountSummary(
      accountId: current.accountId,
      email: current.email,
      isActive: isActive,
      isAccountOperator: current.isAccountOperator,
    );
  }

  @override
  Future<ApiFeedbackList> listFeedback(String status) async {
    directory.feedbackLists.add(status);
    return ApiFeedbackList(newCount: directory.newFeedback, items: const []);
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    await directory.deleteGate?.future;
    if (directory.deleteError case final error?) throw error;
    directory.deletions.add(accountId);
    directory.accounts.removeWhere((account) => account.accountId == accountId);
  }

  @override
  Future<void> setAccountRole(String accountId, bool isAccountOperator) async {
    if (directory.roleFailure case final code?) {
      throw ApiException(statusCode: 409, code: code, message: 'refused');
    }
    directory.roleChanges.add((accountId, isAccountOperator));
    final index = directory.accounts.indexWhere(
      (account) => account.accountId == accountId,
    );
    final current = directory.accounts[index];
    directory.accounts[index] = ApiAccountSummary(
      accountId: current.accountId,
      email: current.email,
      isActive: current.isActive,
      isAccountOperator: isAccountOperator,
      status: current.status,
    );
  }
}

class _ClipboardRecorder {
  String? text;
  final haptics = <String>[];

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            text = (call.arguments as Map)['text'] as String?;
          }
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String);
          }
          return null;
        });
  }

  void uninstall() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  }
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
