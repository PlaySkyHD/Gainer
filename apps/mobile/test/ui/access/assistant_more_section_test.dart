import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/connectors/assistant_connections.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/access/assistant_more_section.dart';
import 'package:gainer_mobile/ui/features/access/connected_apps_screen.dart';
import 'package:gainer_mobile/ui/features/access/connector_guide_screen.dart';

const _stateKey = ValueKey('account-connected-apps');

void main() {
  late MobileAuthController controller;
  late _Api api;

  setUp(() {
    controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
    );
    api = _Api();
  });
  tearDown(() {
    controller.dispose();
    api.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    bool online = true,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: CupertinoPageScaffold(
          child: ListView(
            children: [
              AssistantMoreSection(
                controller: controller,
                assistants: AssistantConnections(api: api, online: online),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String? value(WidgetTester tester) =>
      tester.widget<GainerListRow>(find.byKey(_stateKey)).value;

  void select(MobileArea area) => controller.shell.selectTab(area.index);

  testWidgets('loads the state each time the tab opens', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(api.calls, 0);
    expect(value(tester), isNull);

    select(MobileArea.more);
    await tester.pumpAndSettle();
    expect(value(tester), 'Nicht verbunden');
    // VoiceOver liest die Zeile samt Zustand als ein Element.
    expect(
      find.bySemanticsLabel(RegExp(r'^KI-Assistent\s+Nicht verbunden$')),
      findsOneWidget,
    );

    api.connected = true;
    select(MobileArea.body);
    await tester.pumpAndSettle();
    expect(api.calls, 1);
    select(MobileArea.more);
    await tester.pumpAndSettle();
    expect(value(tester), 'Verbunden');

    // Ein Fehler lässt den letzten Stand stehen.
    api.fail = true;
    select(MobileArea.body);
    select(MobileArea.more);
    await tester.pumpAndSettle();
    expect(api.calls, 3);
    expect(value(tester), 'Verbunden');
    semantics.dispose();
  });

  testWidgets('offline shows no state and calls nothing', (tester) async {
    select(MobileArea.more);
    await pump(tester, online: false);

    expect(api.calls, 0);
    expect(value(tester), isNull);
  });

  testWidgets('„Trainings mitbringen“ leads to the guide; returning reloads '
      'the state', (tester) async {
    select(MobileArea.more);
    await pump(tester);
    expect(value(tester), 'Nicht verbunden');

    await tester.tap(find.byKey(const ValueKey('more-bring-trainings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectorGuideScreen), findsNothing);

    await tester.tap(find.byKey(const ValueKey('more-bring-trainings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bring-trainings-assistant')));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectorGuideScreen), findsOneWidget);

    api.connected = true;
    Navigator.of(tester.element(find.byType(ConnectorGuideScreen))).pop();
    await tester.pumpAndSettle();
    expect(value(tester), 'Verbunden');
  });

  testWidgets('returning from „KI-Assistent“ reloads the state', (
    tester,
  ) async {
    select(MobileArea.more);
    await pump(tester);
    await tester.tap(find.byKey(_stateKey));
    await tester.pumpAndSettle();

    api.connected = true;
    Navigator.of(tester.element(find.byType(ConnectedAppsScreen))).pop();
    await tester.pumpAndSettle();
    expect(value(tester), 'Verbunden');
  });

  testWidgets('coming back from the browser reloads the state', (tester) async {
    void lifecycle(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    select(MobileArea.more);
    await pump(tester);
    expect(value(tester), 'Nicht verbunden');

    lifecycle([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    api.connected = true;
    lifecycle([
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pumpAndSettle();
    expect(value(tester), 'Verbunden');
  });

  for (final scale in [1.4, 2.0]) {
    testWidgets('the state fits 320 pt at scale $scale', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      select(MobileArea.more);
      await pump(tester, textScale: scale);

      expect(value(tester), 'Nicht verbunden');
      expect(tester.takeException(), isNull);
    });
  }
}

class _Api extends ApiClient {
  _Api()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('https://api.example.test'),
        ),
      );

  bool connected = false;
  bool fail = false;
  int calls = 0;

  @override
  Future<List<ApiConnectorSession>> listConnectors() async {
    calls++;
    if (fail) {
      throw const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
    }
    return [
      if (connected)
        ApiConnectorSession(
          id: '20000000-0000-4000-8000-000000000001',
          name: 'ChatGPT',
          createdAt: DateTime.utc(2026, 11, 20),
          lastUsedAt: DateTime.utc(2026, 11, 26),
        ),
    ];
  }
}
