import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_prompt.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../support/personal_data_support.dart';
import '../training/training_test_support.dart';

const _accountA = '00000000-0000-4000-8000-0000000004a1';
const _accountB = '00000000-0000-4000-8000-0000000004b1';

/// Einmal-Öffnen von „Persönliche Daten“ (#424) ohne Shell: Wann darf die
/// Seite von selbst erscheinen, und was gehört zu welchem Konto.
void main() {
  final databases = <LocalDatabase>[];
  final accounts = <PersonalData>[];

  PersonalData account(String accountId) {
    final database = LocalDatabase(NativeDatabase.memory());
    databases.add(database);
    final data = personalDataFor(
      LocalSyncStore(database: database, accountId: accountId),
      now: DateTime(2026, 11, 30, 9),
    );
    accounts.add(data);
    return data;
  }

  tearDown(() async {
    for (final data in accounts) {
      await data.dispose();
    }
    for (final database in databases) {
      await database.close();
    }
    accounts.clear();
    databases.clear();
  });

  Widget app(PersonalData data, {required ValueNotifier<bool> allowed}) =>
      trainingTestApp(
        home: PersonalDataPrompt(
          personalData: data,
          canOpen: () => allowed.value,
          triggers: allowed,
          child: const Text('Übersicht'),
        ),
      );

  testWidgets('wartet, solange es nicht erlaubt ist, und setzt das Flag erst '
      'beim sichtbaren Öffnen', (tester) async {
    final data = account(_accountA);
    final allowed = ValueNotifier(false);
    unawaited(data.onSyncFinished(pulled: true));
    await tester.pumpWidget(app(data, allowed: allowed));
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(data.state.value.promptShown, isFalse);
    expect(data.state.value.promptDue, isTrue);

    allowed.value = true;
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
    expect(data.state.value.promptShown, isTrue);
  });

  testWidgets('ein anderes Vollbild oben verschiebt die Seite', (tester) async {
    final data = account(_accountA);
    final allowed = ValueNotifier(true);
    await tester.pumpWidget(app(data, allowed: allowed));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        CupertinoPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => const Text('Training'),
        ),
      ),
    );
    await settle(tester);
    unawaited(data.onSyncFinished(pulled: true));
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(data.state.value.promptShown, isFalse);

    navigator.pop();
    await settle(tester);
    // Neu geprüft wird bei der nächsten Meldung, etwa dem Tabwechsel.
    allowed.value = false;
    allowed.value = true;
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
  });

  testWidgets('ein Kontowechsel verwirft den ausstehenden Hinweis des alten '
      'Kontos', (tester) async {
    final first = account(_accountA);
    final second = account(_accountB);
    final allowed = ValueNotifier(false);
    unawaited(first.onSyncFinished(pulled: true));
    await tester.pumpWidget(app(first, allowed: allowed));
    await settle(tester);
    expect(first.state.value.promptDue, isTrue);

    // Konto B hat noch keinen bestätigten Profilstand.
    await tester.pumpWidget(app(second, allowed: allowed));
    await settle(tester);
    allowed.value = true;
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(first.state.value.promptShown, isFalse);
    expect(second.state.value.promptShown, isFalse);
  });

  testWidgets('mit vollständigen Angaben öffnet sich nichts', (tester) async {
    final data = account(_accountA);
    final allowed = ValueNotifier(true);
    await tester.runAsync(
      () => data.save(
        const UserProfile(
          birthDate: '1990-05-14',
          heightCm: 178,
          sex: ProfileSex.male,
        ),
        requiredProfileFields.toSet(),
      ),
    );
    unawaited(data.onSyncFinished(pulled: true));
    await tester.pumpWidget(app(data, allowed: allowed));
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(data.state.value.missingRequired, isEmpty);
  });
}
