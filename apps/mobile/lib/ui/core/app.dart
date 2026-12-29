import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../data/services/appearance/appearance_controller.dart';
import '../../data/services/auth/invitation_link.dart';
import '../../data/services/auth/mobile_auth_controller.dart';
import '../../data/services/platform/pigeon_native_route_dispatcher.dart';
import '../features/access/assistant_prompt.dart';
import '../features/access/auth_screen.dart';
import '../features/access/invitation_link_prompt.dart';
import '../features/appearance/appearance_scope.dart';
import '../features/privacy/health_consent_gate.dart';
import '../features/release_notes/release_notes_prompt.dart';
import 'navigation/close_root_routes.dart';
import 'shell/mobile_shell.dart';
import 'theme.dart';

class GainerMobileApp extends StatefulWidget {
  const GainerMobileApp({
    this.configuration,
    this.appearance,
    this.authControllerFactory,
    super.key,
  });

  final MobileAppConfiguration? configuration;

  /// Darstellungswahl, vor `runApp` geladen (`loadGainerApp` in
  /// `main.dart`). Ohne sie (Tests) gilt eine Wahl nur im Speicher mit den
  /// Standards.
  final AppearanceController? appearance;

  /// Nur für Tests: baut den Auth-Controller mit Ersatz für Speicher und
  /// Plattform. Die App gibt ihn beim Schließen selbst frei.
  @visibleForTesting
  final MobileAuthController Function(MobileAppConfiguration configuration)?
  authControllerFactory;

  @override
  State<GainerMobileApp> createState() => _GainerMobileAppState();
}

class _GainerMobileAppState extends State<GainerMobileApp>
    with WidgetsBindingObserver {
  /// Helligkeit von iOS; wirksam wird sie erst über die Darstellungswahl.
  Brightness _brightness =
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  /// Nur gesetzt, wenn die App die Wahl selbst angelegt hat.
  AppearanceController? _ownAppearance;
  MobileAuthController? _auth;
  PigeonNativeRouteDispatcher? _routes;
  final _rootRoutes = RootRouteCloser();

  /// Gilt für den ganzen App-Start, über Kontowechsel hinweg.
  final _startPrompts = StartPromptState();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final configuration = widget.configuration;
    if (configuration != null) {
      final auth =
          widget.authControllerFactory?.call(configuration) ??
          MobileAuthController(configuration: configuration);
      auth.beforeAccountClose = _rootRoutes.closeAll;
      _auth = auth;
      _routes = PigeonNativeRouteDispatcher(consumer: auth);
      auth.initialize();
    }
    // Startet iOS die App über eine Startroute statt über
    // `pushRouteInformation`, steht der Link hier.
    final initialRoute =
        WidgetsBinding.instance.platformDispatcher.defaultRouteName;
    if (initialRoute != Navigator.defaultRouteName) {
      final link = Uri.tryParse(initialRoute);
      if (link != null) _receiveInvitationLink(link);
    }
  }

  /// Dieser Zustand meldet sich in `initState` an, also vor dem `WidgetsApp`
  /// des `CupertinoApp`, und sieht Links deshalb zuerst. Einladungslinks
  /// beantwortet er selbst; sonst würde der Navigator sie per `pushNamed`
  /// öffnen wollen, scheitern und den Link samt Token ins Log schreiben.
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture(_receiveInvitationLink(routeInformation.uri));

  bool _receiveInvitationLink(Uri link) {
    if (!hasInvitationPath(link)) return false;
    final auth = _auth;
    final configuration = widget.configuration;
    if (auth != null &&
        configuration != null &&
        isTrustedInvitationLink(link, apiOrigin: configuration.api)) {
      final token = invitationTokenOf(link);
      // Ein Link ohne Token (etwa mit abgeschnittenem Fragment) öffnet nichts.
      if (token.isNotEmpty) auth.receiveInvitation(token);
    }
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Eine Rollenänderung durch einen anderen Admin wird so beim Zurückkehren
    // sichtbar, ohne neue Anmeldung.
    if (state == AppLifecycleState.resumed) {
      final auth = _auth;
      if (auth == null) return;
      // Danach weiß die App, ob sie wartende Löschungen abfragen darf.
      unawaited(
        auth.refreshAccountRole().whenComplete(auth.refreshDeletionRequests),
      );
    }
  }

  @override
  void didUpdateWidget(GainerMobileApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.appearance != null) {
      _ownAppearance?.dispose();
      _ownAppearance = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routes?.dispose();
    _auth?.dispose();
    _startPrompts.dispose();
    _ownAppearance?.dispose();
    super.dispose();
  }

  AppearanceController get _appearance =>
      widget.appearance ?? (_ownAppearance ??= AppearanceController.inMemory());

  @override
  void didChangePlatformBrightness() {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (brightness == _brightness) return;
    setState(() => _brightness = brightness);
  }

  /// `MediaQuery` baut bei `reduceMotion` nicht neu.
  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final appearance = _appearance;
    // Ein Wechsel baut nur Theme und Scope neu; Navigator, offene Seiten und
    // Eingaben bleiben erhalten.
    return ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => _app(appearance),
    );
  }

  /// Die wirksame Helligkeit gilt überall: in `GainerDesign`,
  /// `CupertinoTheme`, Cupertino-Bausteinen, der Tastatur und für
  /// `MediaQuery.platformBrightnessOf`.
  Widget _app(AppearanceController appearance) {
    final brightness = appearance.effectiveBrightness(_brightness);
    final world = GainerColorWorlds.byId(appearance.value.colorWorldId);
    return CupertinoApp(
      title: 'Gainer',
      navigatorObservers: [_rootRoutes],
      theme: GainerTheme.forWorld(world, brightness),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // iOS meldet „Bewegung reduzieren“ nur als `reduceMotion`.
        final reduceMotion = View.of(context)
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
        return MediaQuery(
          data: media.copyWith(
            platformBrightness: brightness,
            disableAnimations: media.disableAnimations || reduceMotion,
          ),
          child: AppearanceScope(
            controller: appearance,
            child: GainerDesign(colorWorld: world, child: child!),
          ),
        );
      },
      supportedLocales: const [Locale('de')],
      localizationsDelegates: const [
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      debugShowCheckedModeBanner: false,
      // Immer nur die Startseite als erste Route: Eine unbekannte Startroute
      // (etwa ein Einladungslink) erzeugt so keinen Navigationsfehler, der
      // die Route samt Token nennt.
      onGenerateInitialRoutes: (_) => [_homeRoute()],
      onGenerateRoute: (settings) =>
          settings.name == Navigator.defaultRouteName ? _homeRoute() : null,
    );
  }

  Route<void> _homeRoute() => CupertinoPageRoute<void>(
    settings: const RouteSettings(name: Navigator.defaultRouteName),
    builder: (_) => _home(),
  );

  Widget _home() {
    final auth = _auth;
    if (auth == null) return const StartupConfigurationErrorScreen();
    return AnimatedBuilder(
      animation: auth,
      builder: (context, _) {
        if (auth.state == MobileAuthState.starting) {
          return const _StartupScreen();
        }
        final account = auth.account;
        if (account == null) return AuthScreen(controller: auth);
        return InvitationLinkPrompt(
          controller: auth,
          child: HealthConsentGate(
            key: ValueKey('consent:${account.generation}'),
            consent: account.healthConsent,
            decline: auth.declineHealthConsent,
            onRequired: _rootRoutes.closeAll,
            child: ReleaseNotesPrompt(
              controller: auth,
              onDecided: _startPrompts.reportReleaseNotes,
              child: AssistantPrompt(
                key: ValueKey('assistant:${account.generation}'),
                controller: auth,
                account: account,
                start: _startPrompts,
                child: MobileShell(
                  key: ValueKey(
                    '${account.session.userId}:${account.generation}',
                  ),
                  controller: auth,
                  account: account,
                  onPersonalDataPrompt: _startPrompts.reportPersonalData,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class StartupConfigurationErrorScreen extends StatelessWidget {
  const StartupConfigurationErrorScreen({super.key});
  @override
  Widget build(BuildContext context) => const CupertinoPageScaffold(
    child: SafeArea(
      child: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.exclamationmark_circle, size: 44),
                SizedBox(height: 16),
                Text(
                  'Gainer kann noch nicht starten',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 10),
                Text(
                  'Die App benötigt eine gültige API-Konfiguration. Bitte installiere eine korrekt konfigurierte Version.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();
  @override
  Widget build(BuildContext context) => const CupertinoPageScaffold(
    child: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoActivityIndicator(),
            SizedBox(height: 12),
            Text('Sitzung wird geprüft …'),
          ],
        ),
      ),
    ),
  );
}
