import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/connectors/assistant_connections.dart';
import '../../../data/repositories/onboarding/first_steps.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../training_import/training_import_screen.dart';
import 'assistant_sheets.dart';
import 'connector_guide_screen.dart';

/// Ergebnis des Sheets; null beim Wischen, X und Tippen auf den Hintergrund.
enum _Outcome {
  setUp,
  screenshots,
  close,

  /// Eine Einladung kam dazwischen; das Sheet kommt danach wieder.
  yielded,
}

/// Was die Sheets nach dem Start voneinander wissen müssen. Gehört dem
/// App-Zustand: Die Widgets entstehen bei jedem Öffnen eines Kontos neu.
class StartPromptState {
  final ValueNotifier<bool?> _releaseNotesShown = ValueNotifier(null);

  /// Ob „Neu in Gainer“ in diesem App-Start erschienen ist; null, solange es
  /// noch nicht entschieden ist.
  ValueListenable<bool?> get releaseNotesShown => _releaseNotesShown;

  final ValueNotifier<bool> _personalDataOpen = ValueNotifier(false);

  /// Ob „Persönliche Daten“ gerade offen ist, weil die App die Seite nach dem
  /// ersten Sync eines neuen Kontos von selbst geöffnet hat.
  ValueListenable<bool> get personalDataOpen => _personalDataOpen;

  /// Konten, für die dieser App-Start schon über den Hinweis entschieden hat.
  final Set<String> decidedAccounts = {};

  /// Einmal gezeigt bleibt für den ganzen Start gezeigt.
  void reportReleaseNotes(bool shown) {
    if (_releaseNotesShown.value != true) _releaseNotesShown.value = shown;
  }

  void reportPersonalData(bool open) => _personalDataOpen.value = open;

  void dispose() {
    _releaseNotesShown.dispose();
    _personalDataOpen.dispose();
  }
}

/// Zeigt Konten ohne verbundenen KI-Assistenten nach dem Start einmal je
/// Konto und Gerät ein Sheet: neuen Konten die Auswahl „Bisherige Trainings
/// mitbringen“, bestehenden den Hinweis auf den Assistenten.
///
/// Entscheidet höchstens einmal je App-Start und Konto. Passt der Moment
/// nicht (Training, Ladefehler, „Neu in Gainer“ …), kommt das Sheet beim
/// nächsten Start. Einer offenen Einladung weicht es, ohne als gesehen zu
/// gelten. Öffnet die App zuerst „Persönliche Daten“, folgt es danach.
class AssistantPrompt extends StatefulWidget {
  const AssistantPrompt({
    required this.controller,
    required this.account,
    required this.start,
    required this.child,
    super.key,
  });

  final MobileAuthController controller;

  /// Fest für die Lebenszeit des Widgets; ein neu geöffnetes Konto braucht
  /// einen neuen Schlüssel.
  final AccountScope account;
  final StartPromptState start;
  final Widget child;

  @override
  State<AssistantPrompt> createState() => _AssistantPromptState();
}

class _AssistantPromptState extends State<AssistantPrompt> {
  late final Listenable _triggers;
  bool _checking = false;
  bool _checkAgain = false;
  ModalRoute<_Outcome>? _sheetRoute;

  /// Die App hat das Sheet selbst entfernt (Einwilligung, Kontowechsel);
  /// danach entsteht dieses Widget neu und prüft wieder.
  bool _stopped = false;

  AccountScope get _account => widget.account;

  bool get _decided =>
      widget.start.decidedAccounts.contains(_account.session.userId);

  bool get _accountOpen =>
      mounted &&
      identical(widget.controller.account, _account) &&
      _account.isSessionActive() &&
      _account.healthConsent.granted.value != false;

  bool get _invitationPending =>
      widget.controller.pendingInvitationToken != null;

  /// Danach prüft das Widget im selben Start erneut.
  bool get _waiting =>
      _invitationPending || widget.start.personalDataOpen.value;

  @override
  void initState() {
    super.initState();
    _triggers = Listenable.merge([
      widget.controller,
      widget.start.releaseNotesShown,
      widget.start.personalDataOpen,
      _account.firstSteps.phase,
    ])..addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onChanged());
  }

  @override
  void dispose() {
    _triggers.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    final route = _sheetRoute;
    // Nie gleichzeitig mit dem Einladungsdialog: das Sheet weicht.
    if (route != null && route.isActive && _invitationPending) {
      route.navigator?.removeRoute(route, _Outcome.yielded);
    }
    if (_checking) {
      _checkAgain = true;
      return;
    }
    unawaited(_run());
  }

  /// Eine Änderung während einer Prüfung prüft danach erneut.
  Future<void> _run() async {
    _checking = true;
    try {
      do {
        _checkAgain = false;
        await _checkSafely();
      } while (_checkAgain && mounted);
    } finally {
      _checking = false;
    }
  }

  /// Ein Fehler (Verbindungen nicht ladbar, Datenbank schon zu) zeigt still
  /// nichts; der nächste Start prüft erneut.
  Future<void> _checkSafely() async {
    try {
      await _check();
    } on Object {
      if (_accountOpen) _decide();
    }
  }

  void _decide() => widget.start.decidedAccounts.add(_account.session.userId);

  Future<void> _check() async {
    if (_stopped || _decided || !_accountOpen) return;
    if (!_account.online || _waiting) return;
    final notesShown = widget.start.releaseNotesShown.value;
    if (notesShown == null) return;
    if (notesShown || await _seen()) return _decide();
    // Ohne vollständigen Pull steht nicht fest, ob das Konto neu ist.
    await _account.firstSteps.ensureLoaded();
    if (!_phaseKnown) return;
    if (await _exercising()) return _decide();
    final connected = (await _account.assistants.list()).isNotEmpty;
    if (!_accountOpen) return;
    // Den Merker setzt schon das Laden der Liste.
    if (connected) return _decide();
    final outdated = await _outdated();
    if (!_accountOpen || _waiting) return;
    if (outdated || !_fitsNow()) return _decide();
    await _show();
  }

  /// Während der Abfrage kann ein Training begonnen oder „Mehr“ mit einer
  /// neueren Abfrage eine Verbindung gefunden und den Merker gesetzt haben.
  Future<bool> _outdated() async => await _exercising() || await _seen();

  bool get _phaseKnown => switch (_account.firstSteps.phase.value) {
    FirstStepsPhase.active || FirstStepsPhase.done => true,
    FirstStepsPhase.loading || FirstStepsPhase.undecided => false,
  };

  Future<bool> _seen() async =>
      await _account.store.readSyncMetadata(assistantPromptStateKey) != null;

  Future<bool> _exercising() async =>
      await _account.cardio.readDraft() != null ||
      (await _account.training.readDiary()).any((workout) => workout.isActive);

  /// Letzte Prüfung ohne `await` bis zum Anzeigen: Während [_outdated] den
  /// Merker liest, kann eine neuere Antwort eine Verbindung melden.
  bool _fitsNow() => !_account.assistants.foundAssistant && _homeIsFree();

  /// Nichts liegt über der Startseite, und niemand tippt gerade.
  bool _homeIsFree() {
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    if (_tabHasSubpage()) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused?.findAncestorWidgetOfExactType<EditableText>() == null;
  }

  /// Jeder Tab hat seinen eigenen Navigator unter der Startseite; es zählt der
  /// sichtbare.
  bool _tabHasSubpage() {
    var open = false;
    void visit(Element element) {
      if (element case StatefulElement(state: final NavigatorState navigator)) {
        open |= navigator.canPop();
        return;
      }
      if (element.widget case Offstage(offstage: true)) return;
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return open;
  }

  Future<void> _show() async {
    final isNew = _account.firstSteps.phase.value == FirstStepsPhase.active;
    var closedByUser = false;
    final outcome = await showGainerSheet<_Outcome>(
      context: context,
      builder: (sheetContext) {
        _sheetRoute = ModalRoute.of<_Outcome>(sheetContext);
        // Vor diesem ersten Bau kannte [_onChanged] die Route noch nicht.
        if (_invitationPending) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _onChanged());
        }
        void setUp() => Navigator.of(sheetContext).pop(_Outcome.setUp);
        void screenshots() =>
            Navigator.of(sheetContext).pop(_Outcome.screenshots);
        void close() => Navigator.of(sheetContext).pop(_Outcome.close);
        return PopScope<_Outcome>(
          // Tasten, Wischen, X und Hintergrund schließen per `pop`. Entfernt
          // die App die Route selbst (Einladung, Einwilligung, Abmelden),
          // meldet sich hier nichts, und das Sheet gilt nicht als gesehen.
          onPopInvokedWithResult: (didPop, _) => closedByUser |= didPop,
          child: isNew
              ? BringTrainingsSheet(
                  onScreenshots: screenshots,
                  onConnect: setUp,
                  onClose: close,
                  closeLabel: 'Ohne Übernahme starten',
                )
              : AssistantHintSheet(onSetUp: setUp, onLater: close),
        );
      },
    );
    _sheetRoute = null;
    if (outcome == _Outcome.yielded) return;
    if (!closedByUser) {
      _stopped = true;
      return;
    }
    _decide();
    unawaited(_markSeen());
    if (!mounted) return;
    if (outcome == _Outcome.screenshots) {
      return openTrainingImport(context, widget.controller);
    }
    if (outcome != _Outcome.setUp) return;
    await openConnectorGuide(context, widget.controller);
    // Vielleicht hat der Nutzer gerade verbunden; „Mehr“ zeigt den Stand.
    await _account.assistants.refresh();
  }

  Future<void> _markSeen() async {
    try {
      await _account.store.writeSyncMetadata(
        assistantPromptStateKey,
        assistantPromptDone,
      );
    } on Object {
      // Ohne Speicher erscheint das Sheet beim nächsten Start erneut.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
