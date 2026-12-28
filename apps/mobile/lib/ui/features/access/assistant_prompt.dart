import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/onboarding/first_steps.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import 'assistant_sheets.dart';
import 'connector_guide_screen.dart';

/// Merker je Gerät und Konto; nicht synchronisiert.
const assistantPromptStateKey = 'assistantPrompt:state';

const _done = 'done';

/// Ergebnis des Sheets; null beim Wischen, X und Tippen auf den Hintergrund.
enum _Outcome {
  setUp,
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

  /// Konten, für die dieser App-Start schon über den Hinweis entschieden hat.
  final Set<String> decidedAccounts = {};

  /// Einmal gezeigt bleibt für den ganzen Start gezeigt.
  void reportReleaseNotes(bool shown) {
    if (_releaseNotesShown.value != true) _releaseNotesShown.value = shown;
  }

  void dispose() => _releaseNotesShown.dispose();
}

/// Zeigt Konten ohne verbundenen KI-Assistenten nach dem Start einmal je
/// Konto und Gerät ein Sheet: neuen Konten die Auswahl „Bisherige Trainings
/// mitbringen“, bestehenden den Hinweis auf den Assistenten.
///
/// Entscheidet höchstens einmal je App-Start und Konto. Passt der Moment
/// nicht (Training, Ladefehler, „Neu in Gainer“ …), kommt das Sheet beim
/// nächsten Start. Einer offenen Einladung weicht es, ohne als gesehen zu
/// gelten.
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

  @override
  void initState() {
    super.initState();
    _triggers = Listenable.merge([
      widget.controller,
      widget.start.releaseNotesShown,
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
    if (!_account.online || _invitationPending) return;
    final notesShown = widget.start.releaseNotesShown.value;
    if (notesShown == null) return;
    if (notesShown || await _seen()) return _decide();
    // Ohne vollständigen Pull steht nicht fest, ob das Konto neu ist.
    await _account.firstSteps.ensureLoaded();
    if (!_phaseKnown) return;
    if (await _exercising()) return _decide();
    final connected = (await _account.assistants.list()).isNotEmpty;
    if (!_accountOpen) return;
    if (connected) {
      // Nach einem bewussten Trennen soll kein Hinweis kommen.
      _decide();
      return _markSeen();
    }
    // Während der Abfrage kann ein Training begonnen haben.
    final exercising = await _exercising();
    if (!_accountOpen || _invitationPending) return;
    if (exercising || !_homeIsFree()) return _decide();
    await _show();
  }

  bool get _phaseKnown => switch (_account.firstSteps.phase.value) {
    FirstStepsPhase.active || FirstStepsPhase.done => true,
    FirstStepsPhase.loading || FirstStepsPhase.undecided => false,
  };

  Future<bool> _seen() async =>
      await _account.store.readSyncMetadata(assistantPromptStateKey) != null;

  Future<bool> _exercising() async =>
      await _account.cardio.readDraft() != null ||
      (await _account.training.readDiary()).any((workout) => workout.isActive);

  /// Nichts liegt über der Startseite, und niemand tippt gerade.
  bool _homeIsFree() {
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused?.findAncestorWidgetOfExactType<EditableText>() == null;
  }

  Future<void> _show() async {
    final isNew = _account.firstSteps.phase.value == FirstStepsPhase.active;
    var closedByUser = false;
    final outcome = await showGainerSheet<_Outcome>(
      context: context,
      builder: (sheetContext) {
        _sheetRoute = ModalRoute.of<_Outcome>(sheetContext);
        void setUp() => Navigator.of(sheetContext).pop(_Outcome.setUp);
        void close() => Navigator.of(sheetContext).pop(_Outcome.close);
        return PopScope<_Outcome>(
          // Tasten, Wischen, X und Hintergrund schließen per `pop`. Entfernt
          // die App die Route selbst (Einladung, Einwilligung, Abmelden),
          // meldet sich hier nichts, und das Sheet gilt nicht als gesehen.
          onPopInvokedWithResult: (didPop, _) => closedByUser |= didPop,
          child: isNew
              ? BringTrainingsSheet(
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
    if (outcome != _Outcome.setUp || !mounted) return;
    await openConnectorGuide(context, widget.controller);
    // Vielleicht hat der Nutzer gerade verbunden; „Mehr“ zeigt den Stand.
    await _account.assistants.refresh();
  }

  Future<void> _markSeen() async {
    try {
      await _account.store.writeSyncMetadata(assistantPromptStateKey, _done);
    } on Object {
      // Ohne Speicher erscheint das Sheet beim nächsten Start erneut.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
