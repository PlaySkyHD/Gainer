import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/feedback/feedback_repository.dart';
import '../../../data/repositories/health/health_body_composition_sync.dart';
import '../../../data/repositories/health/health_steps_sync.dart';
import '../../../data/repositories/insights/week_review_source.dart';
import '../../../data/repositories/insights/year_review_share_service.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../../../data/repositories/strava/strava_service.dart';
import '../../../data/repositories/sync/data_export_service.dart';
import '../../../data/repositories/sync/sync_status.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../../data/services/platform/pigeon_url_share_platform.dart';
import '../../../data/services/platform/pigeon_year_review_sound_platform.dart';
import '../../../domain/models/sharing/share_link_heart_rate.dart';
import '../../features/access/account_operator_screen.dart';
import '../../features/access/assistant_more_section.dart';
import '../../features/access/logout_everywhere.dart';
import '../../features/access/passkeys_screen.dart';
import '../../features/appearance/appearance_more_section.dart';
import '../../features/body/body_screen.dart';
import '../../features/body/health/health_review_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/calendar/first_steps_view_model.dart'
    show CalendarOnboarding;
import '../../features/cardio/cardio_feature.dart';
import '../../features/cardio/cardio_live_screen.dart';
import '../../features/cardio/cardio_settings_screen.dart';
import '../../features/feedback/feedback_screen.dart';
import '../../features/licenses/licenses_screen.dart';
import '../../features/nutrition/nutrition_screen.dart';
import '../../features/privacy/privacy_screen.dart';
import '../../features/profile/personal_data_prompt.dart';
import '../../features/profile/personal_data_screen.dart';
import '../../features/reminders/reminders_more_section.dart';
import '../../features/sharing/share_link_feature.dart';
import '../../features/sharing/share_links_screen.dart';
import '../../features/strava/strava_screen.dart';
import '../../features/sync/data_export_screen.dart';
import '../../features/sync/sync_screen.dart';
import '../../features/training/compact_training_bar.dart';
import '../../features/training/training_home_screen.dart';
import '../../features/training/workout_screen.dart';
import '../../features/year_review/year_review_feature.dart';
import '../components/components.dart';
import '../navigation/single_instance_route.dart';
import '../theme.dart';
import '../view_models/mobile_shell_view_model.dart';
import 'mobile_tab_scaffold.dart';
import 'more_account_panel.dart';
import 'sync_now_section.dart';
import 'sync_status_banner.dart';
import 'widgets_more_section.dart';

/// Öffnet „Sync & Gerät“ aus dem Mehr-Menü oder dem Konflikthinweis, aber
/// nur einmal: Der Hinweis liegt über den Tabs und bliebe sonst über einer
/// schon offenen Seite antippbar. Danach zählt der Status neu, weil die Seite
/// Konflikte direkt im Speicher auflöst.
Future<void> openSyncScreen(BuildContext context, AccountScope account) async {
  await pushSingleInstance<void>(
    context,
    key: 'sync-screen',
    fullscreenDialog: false,
    builder: (_) => ValueListenableBuilder<SyncStatus>(
      valueListenable: account.syncStatus,
      builder: (_, status, _) => SyncScreen(
        sync: account.sync,
        isOnline: account.online,
        accountId: account.store.accountId,
        apiOrigin: account.api.configuration.canonicalApiOrigin,
        isWriter: status.writerKnown ? status.isWriter : null,
        onBecameWriter: account.markThisDeviceWriter,
        isScopeActive: account.isSessionActive,
        synchronize: account.synchronize,
        syncStatus: account.syncStatus,
      ),
    ),
  );
  await account.refreshSyncStatus();
}

class MobileShell extends StatelessWidget {
  const MobileShell({
    required this.controller,
    required this.account,
    this.onPersonalDataPrompt,
    super.key,
  });

  final MobileAuthController controller;
  final AccountScope account;

  /// Ob die von selbst geöffnete Seite „Persönliche Daten“ gerade offen ist.
  final ValueChanged<bool>? onPersonalDataPrompt;

  /// Die Seite öffnet sich nur von selbst auf der Übersicht, ohne laufendes
  /// Training oder Cardio und solange dieses Konto aktiv ist.
  bool _canPromptPersonalData() =>
      account.isSessionActive() &&
      controller.shell.selectedArea == MobileArea.calendar &&
      account.activeWorkout.active == null &&
      !account.cardioSession.isRunning;

  @override
  Widget build(BuildContext context) {
    return _ActiveWorkoutOpener(
      model: controller.shell,
      account: account,
      shareLinks: _shareLinksOf(controller, account),
      child: PersonalDataPrompt(
        personalData: account.personalData,
        canOpen: _canPromptPersonalData,
        onOpenChanged: onPersonalDataPrompt,
        triggers: Listenable.merge([
          controller.shell,
          account.activeWorkout,
          account.cardioSession,
        ]),
        beforeFirstCheck: () => Future.wait([
          account.activeWorkout.load(),
          account.cardioSession.restored,
        ]),
        child: _tabs(),
      ),
    );
  }

  /// Wechselt zu „Mehr“ und öffnet die Kontoverwaltung darüber; danach
  /// zählt die App die wartenden Löschungen neu.
  Future<void> _openAccountOperator(
    BuildContext context,
    MobileShellViewModel model,
  ) async {
    model.selectTab(MobileArea.more.index);
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        builder: (_) => AccountOperatorScreen(controller: controller),
      ),
    );
    await controller.refreshDeletionRequests();
  }

  Widget _tabs() {
    return ChangeNotifierProvider<MobileShellViewModel>.value(
      value: controller.shell,
      child: Consumer<MobileShellViewModel>(
        builder: (context, model, _) => MobileTabScaffold(
          model: model,
          compactTrainingBar: CompactTrainingBar(
            activeWorkout: account.activeWorkout,
            repository: account.training,
          ),
          contentWrapper: (context, content) => SyncStatusBanner(
            status: account.syncStatus,
            synchronize: account.synchronize,
            onOpenConflicts: () => openSyncScreen(context, account),
            child: DeletionRequestsBanner(
              count: account.pendingDeletionRequests,
              onOpen: () => _openAccountOperator(context, model),
              child: content,
            ),
          ),
          tabBuilder: (context, area) => CupertinoTabView(
            builder: (context) => switch (area) {
              MobileArea.training => TrainingHomeScreen(
                repository: account.training,
                activeWorkout: account.activeWorkout,
                cardio: _cardioOf(account, _shareLinksOf(controller, account)),
                reviews: _reviewsOf(account),
                shareLinks: _shareLinksOf(controller, account),
                tab: (
                  changes: model,
                  isVisible: () => model.selectedIndex == area.index,
                  openCalendarDay: model.openCalendarDay,
                ),
              ),
              MobileArea.nutrition => NutritionScreen(
                viewModel: account.nutritionViewModel,
                training: account.training,
                visibility: model,
                isVisible: () => model.selectedIndex == area.index,
                refresh: account.syncStatus,
                shareLinks: _shareLinksOf(controller, account),
              ),
              MobileArea.body => BodyScreen(
                viewModel: account.bodyViewModel,
                cardio: _cardioOf(account, _shareLinksOf(controller, account)),
                overview: account.progressViewModel,
                visibility: model,
                isVisible: () => model.selectedIndex == area.index,
                syncStatus: account.syncStatus,
              ),
              MobileArea.calendar => CalendarScreen(
                training: account.training,
                activeWorkout: account.activeWorkout,
                cardioSessions: account.cardio,
                cardio: _cardioOf(account, _shareLinksOf(controller, account)),
                nutrition: account.nutritionViewModel.repository,
                overview: account.progressViewModel,
                onOpenArea: (area) => model.selectTab(area.index),
                onOpenNutritionDay: (localDate) {
                  account.nutritionViewModel.selectDate(localDate);
                  model.selectTab(MobileArea.nutrition.index);
                },
                steps: switch (account.bodyViewModel.health) {
                  final health? => HealthStepsSync(
                    health: health,
                    body: account.bodyViewModel.repository,
                  ),
                  null => null,
                },
                bodyComposition: switch (account.bodyViewModel.health) {
                  final health? => HealthBodyCompositionSync(
                    health: health,
                    body: account.bodyViewModel.repository,
                  ),
                  null => null,
                },
                measurementImports: account.measurementImports,
                onOpenCheckInDay: (localDate) {
                  account.bodyViewModel.requestCheckIn(localDate);
                  model.selectTab(MobileArea.body.index);
                },
                visibility: model,
                isVisible: () => model.selectedIndex == area.index,
                takeRequestedDay: model.takeRequestedCalendarDay,
                refresh: Listenable.merge([
                  account.syncStatus,
                  account.activeWorkout,
                  account.healthImport?.recoveryChanges,
                ]),
                onboarding: CalendarOnboarding(
                  personalData: account.personalData,
                  openPersonalData: () =>
                      openPersonalData(context, account.personalData),
                  firstSteps: account.firstSteps,
                  openGoalEditor: () {
                    account.bodyViewModel.requestGoalEditor();
                    model.selectTab(MobileArea.body.index);
                  },
                  calculator: account.bodyViewModel.energyCalculator,
                ),
                reviews: _reviewsOf(account),
                shareLinks: _shareLinksOf(controller, account),
              ),
              MobileArea.more => _MoreScreen(
                controller: controller,
                account: account,
              ),
            },
          ),
        ),
      ),
    );
  }
}

GainerReviews _reviewsOf(AccountScope account) =>
    (week: _weekReviewOf(account), year: _yearReviewOf(account));

/// Wochenrückschau aus den lokalen Daten des Kontos.
WeekReviewSource _weekReviewOf(AccountScope account) => LocalWeekReviewSource(
  training: account.training,
  nutrition: account.nutritionViewModel.repository,
  body: account.bodyViewModel.repository,
  cardio: account.cardio,
  onSeen: account.reminders?.requestRefresh,
);

/// Jahresrückblick aus den lokalen Daten des Kontos.
YearReviewFeature _yearReviewOf(AccountScope account) => YearReviewFeature(
  source: account.yearReview,
  share: YearReviewShareService(),
  sounds: PigeonYearReviewSoundPlatform(),
  clock: () => account.training.nowUtc().toLocal(),
  openWorkout: (context, workoutId) => openWorkoutScreen(
    context,
    repository: account.training,
    activeWorkout: account.activeWorkout,
    workoutId: workoutId,
  ),
);

/// Teilen-Links des Kontos für Training, Ernährungstag, Wochenrückschau,
/// Monatsansicht und „Mehr“.
ShareLinkFeature _shareLinksOf(
  MobileAuthController controller,
  AccountScope account,
) => ShareLinkFeature(
  repository: account.shareLinks,
  synchronize: () async {
    await account.synchronize();
  },
  syncStatus: account.syncStatus,
  share: PigeonUrlSharePlatform(),
  externalUrls: controller.externalUrls,
  heartRateAvailable: (target) => shareLinkHeartRateAvailable(
    target,
    readWorkout: account.training.readWorkout,
    readWorkoutsStartedOn: account.training.readWorkoutsStartedOn,
    readCardioSession: account.cardio.readSession,
  ),
);

/// Cardio des Kontos; [shareLinks] für „Teilen“ im Cardio-Detail.
CardioFeature _cardioOf(AccountScope account, ShareLinkFeature shareLinks) =>
    CardioFeature(
      repository: account.cardio,
      session: account.cardioSession,
      health: account.cardioHealth,
      body: account.bodyViewModel.repository,
      strava: account.online ? ApiStravaService(api: account.api) : null,
      shareLinks: shareLinks,
    );

/// Öffnet das aktive Training, wenn der Controller es nach einem Tab-Wechsel
/// angefordert hat. Nur ein Training des aktuellen, noch aktiven Kontos.
class _ActiveWorkoutOpener extends StatefulWidget {
  const _ActiveWorkoutOpener({
    required this.model,
    required this.account,
    required this.shareLinks,
    required this.child,
  });

  final MobileShellViewModel model;
  final AccountScope account;

  /// Für „Als Link teilen“ in beendeten Trainings.
  final ShareLinkFeature shareLinks;
  final Widget child;

  @override
  State<_ActiveWorkoutOpener> createState() => _ActiveWorkoutOpenerState();
}

class _ActiveWorkoutOpenerState extends State<_ActiveWorkoutOpener> {
  @override
  void initState() {
    super.initState();
    widget.account.activeWorkout.cardio = _cardioOf(
      widget.account,
      widget.shareLinks,
    );
    widget.account.activeWorkout.shareLinks = widget.shareLinks;
    widget.model.addListener(_handleRequest);
    // Nach einem Kaltstart kann die angetippte Mitteilung schon warten.
    _openYearReviewAfterFrame();
  }

  @override
  void didUpdateWidget(_ActiveWorkoutOpener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.account, widget.account)) {
      oldWidget.account.activeWorkout.cardio = null;
      widget.account.activeWorkout.cardio = _cardioOf(
        widget.account,
        widget.shareLinks,
      );
      oldWidget.account.activeWorkout.shareLinks = null;
    }
    widget.account.activeWorkout.shareLinks = widget.shareLinks;
    if (!identical(oldWidget.model, widget.model)) {
      oldWidget.model.removeListener(_handleRequest);
      widget.model.addListener(_handleRequest);
    }
  }

  @override
  void dispose() {
    widget.model.removeListener(_handleRequest);
    super.dispose();
  }

  void _handleRequest() {
    if (widget.model.takeRequestedCloseOverlays()) {
      // Vollbilder (Training, Cardio) und Sheets liegen im Root-Navigator
      // über den Tabs; ohne Schließen wechselte der Tab unsichtbar darunter.
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    }
    _openYearReviewAfterFrame();
    if (widget.model.takeRequestedCardio()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final account = widget.account;
        if (!account.isSessionActive() || !account.cardioSession.isRunning) {
          return;
        }
        openCardioLive(context, _cardioOf(account, widget.shareLinks));
      });
      return;
    }
    final workoutId = widget.model.takeRequestedWorkout();
    if (workoutId == null) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openWorkout(workoutId),
    );
  }

  void _openYearReviewAfterFrame() {
    if (!widget.model.takeRequestedYearReview()) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !widget.account.isSessionActive()) return;
        openYearReview(context, _yearReviewOf(widget.account));
      })
      ..ensureVisualUpdate();
  }

  void _openWorkout(String workoutId) {
    if (!mounted) return;
    final account = widget.account;
    if (!account.isSessionActive() ||
        account.activeWorkout.active?.workoutId != workoutId) {
      return;
    }
    openWorkoutScreen(
      context,
      repository: account.training,
      activeWorkout: account.activeWorkout,
      workoutId: workoutId,
    );
    // „Beenden“ der Uhr fragt erst im nächsten Frame: Das Nach-vorn-Holen
    // hat dann Dialoge über dem Screen geschlossen, und ein so ohne Wahl
    // geschlossener Fehlwerte-Dialog hat seine Anfrage neu vorgemerkt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && account.isSessionActive()) {
        account.activeWorkout.deliverFinishRequest(workoutId);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _MoreScreen extends StatelessWidget {
  const _MoreScreen({required this.controller, required this.account});
  final MobileAuthController controller;
  final AccountScope account;

  @override
  Widget build(BuildContext context) {
    void openPersonal() => openPersonalData(context, account.personalData);
    return GainerScaffold(
      title: 'Mehr',
      children: [
        MoreAccountPanel(
          email: account.session.email,
          online: account.online,
          onTap: openPersonal,
        ),
        const SizedBox(height: GainerSpacing.l),
        ValueListenableBuilder<PersonalDataState>(
          valueListenable: account.personalData.state,
          builder: (context, state, _) => GainerGroupedSection(
            header: 'Über dich',
            children: [
              GainerListRow(
                key: const ValueKey('more-personal-data'),
                title: 'Persönliche Daten',
                leadingIcon: CupertinoIcons.person_crop_circle,
                // Rechts daneben wäre der Titel auf 390 pt umgebrochen.
                subtitle: state.missingRequired.isEmpty
                    ? null
                    : 'Angaben fehlen',
                trailing: state.missingRequired.isEmpty
                    ? null
                    : const _MissingMark(),
                showChevron: true,
                onTap: openPersonal,
              ),
            ],
          ),
        ),
        ..._moreSections(context),
      ],
    );
  }

  void _push(BuildContext context, WidgetBuilder builder) =>
      Navigator.of(context).push(CupertinoPageRoute<void>(builder: builder));

  /// Gruppen nach Aufgabe: KI-Assistent, Daten, Cardio und Gesundheit,
  /// Mitteilungen, Widgets, Verbindungen, Konto, App, Info, Rechtliches; das
  /// Abmelden steht als eigene Gruppe am Ende.
  List<Widget> _moreSections(BuildContext context) => [
    const SizedBox(height: GainerSpacing.l),
    AssistantMoreSection(
      controller: controller,
      assistants: account.assistants,
    ),
    const SizedBox(height: GainerSpacing.l),
    SyncNowSection(
      online: account.online,
      synchronize: account.synchronize,
      status: account.syncStatus,
      header: 'Daten & Sync',
      trailingRows: [
        GainerListRow(
          title: 'Sync & Gerät',
          leadingIcon: CupertinoIcons.arrow_2_squarepath,
          showChevron: true,
          onTap: () => openSyncScreen(context, account),
        ),
        GainerListRow(
          key: const ValueKey('account-data-export'),
          title: 'Daten exportieren',
          leadingIcon: CupertinoIcons.square_arrow_up,
          showChevron: true,
          onTap: () => _push(
            context,
            (_) => DataExportScreen(
              service: ApiDataExportService(api: account.api),
              online: account.online,
              status: account.syncStatus,
            ),
          ),
        ),
        ValueListenableBuilder<int?>(
          valueListenable: account.shareLinks.activeCount,
          builder: (context, count, _) => GainerListRow(
            key: const ValueKey('account-share-links'),
            title: ShareLinksTexts.title,
            leadingIcon: CupertinoIcons.link,
            value: count?.toString(),
            showChevron: true,
            onTap: () => _push(
              context,
              (_) =>
                  ShareLinksScreen(feature: _shareLinksOf(controller, account)),
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    GainerGroupedSection(
      // Die Gruppe enthält Cardio und Apple Health (Spec 9.6).
      header: 'Cardio & Gesundheit',
      children: [
        GainerListRow(
          title: 'Cardio',
          leadingIcon: CupertinoIcons.heart_circle,
          showChevron: true,
          onTap: () => openCardioSettings(
            context,
            preferences: account.cardio.preferences,
            feature: _cardioOf(account, _shareLinksOf(controller, account)),
          ),
        ),
        GainerListRow(
          title: 'Apple Health',
          leadingIcon: CupertinoIcons.heart,
          showChevron: true,
          onTap: () => _push(
            context,
            (_) => HealthReviewScreen(
              viewModel: account.healthViewModel,
              activityImport: account.healthImport,
              workoutAutoExport: account.healthWorkoutExport,
              measurementImports: account.measurementImports,
              authorization: account.healthAuthorization,
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    if (account.reminders case final reminders?) ...[
      RemindersMoreSection(scheduler: reminders),
      const SizedBox(height: GainerSpacing.l),
    ],
    WidgetsMoreSection(publisher: account.nativeLifecycle.todayWidget),
    const SizedBox(height: GainerSpacing.l),
    GainerGroupedSection(
      header: 'Verbindungen',
      children: [
        GainerListRow(
          title: 'Strava',
          leadingIcon: CupertinoIcons.arrow_up_right_circle,
          showChevron: true,
          onTap: () => _push(
            context,
            (_) => StravaScreen(
              service: ApiStravaService(api: account.api),
              online: account.online,
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    // Die Rolle kann sich ändern, während das Konto offen ist; „Mehr“ folgt
    // ihr ohne neue Anmeldung.
    ValueListenableBuilder<bool>(
      valueListenable: account.accountOperator,
      builder: (context, isAccountOperator, _) => GainerGroupedSection(
        header: 'Konto',
        children: [
          GainerListRow(
            title: 'Passkeys',
            leadingIcon: CupertinoIcons.lock_shield,
            showChevron: true,
            onTap: () =>
                _push(context, (_) => PasskeysScreen(controller: controller)),
          ),
          if (isAccountOperator)
            GainerListRow(
              key: const ValueKey('account-operator-row'),
              title: 'Kontoverwaltung',
              leadingIcon: CupertinoIcons.person_2,
              showChevron: true,
              onTap: () => _push(
                context,
                (_) => AccountOperatorScreen(controller: controller),
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: GainerSpacing.l),
    const AppearanceMoreSection(),
    const SizedBox(height: GainerSpacing.l),
    GainerGroupedSection(
      header: 'Info',
      children: [
        GainerListRow(
          key: const ValueKey('account-feedback'),
          title: 'Feedback senden',
          leadingIcon: CupertinoIcons.bubble_left,
          showChevron: true,
          onTap: () => _push(
            context,
            (_) => FeedbackScreen(
              repository: ApiFeedbackRepository(
                api: account.api,
                online: account.online,
                appVersion: controller.appVersion,
              ),
              dictation: controller.dictation,
            ),
          ),
        ),
        GainerListRow(
          key: const ValueKey('account-licenses'),
          title: 'Lizenzen',
          leadingIcon: CupertinoIcons.doc_text,
          showChevron: true,
          onTap: () => _push(context, (_) => const LicensesScreen()),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    GainerGroupedSection(
      header: 'Rechtliches',
      children: [
        GainerListRow(
          key: const ValueKey('account-privacy-policy'),
          title: 'Datenschutz',
          leadingIcon: CupertinoIcons.lock_shield,
          showChevron: true,
          onTap: () => _push(
            context,
            (_) => PrivacyScreen(
              consent: account.aiConsent,
              healthConsent: account.healthConsent,
              revokeHealthConsent: controller.revokeHealthConsent,
              requestAccountDeletion: controller.requestAccountDeletion,
              openPrivacyPolicy: () => controller.externalUrls.openExternalUrl(
                controller.configuration.privacyPolicyUri,
              ),
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    LogoutSection(
      online: account.online,
      logout: controller.logout,
      logoutEverywhere: controller.logoutEverywhere,
    ),
  ];
}

/// Warnsymbol rechts in der Zeile (Dreieck in Warnfarbe, Spec 3.4); die
/// Bedeutung trägt „Angaben fehlen“. Der Schlüssel bleibt für Tests und
/// Szenarien stabil.
class _MissingMark extends StatelessWidget {
  const _MissingMark();

  @override
  Widget build(BuildContext context) {
    return GainerGlyphIcon(
      GainerGlyph.warning,
      key: const ValueKey('more-personal-data-dot'),
      size: GainerDesign.glyph(context, 18),
      color: GainerDesign.colorsOf(context).warning,
    );
  }
}
