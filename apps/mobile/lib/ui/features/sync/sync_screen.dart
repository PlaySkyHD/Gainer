import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../data/models/api/sync_api_models.dart'
    show CompleteSyncHandoverResponse;
import '../../../data/models/local/local_mutation.dart';
import '../../../data/repositories/sync/local_conflict_recovery.dart'
    show
        bodyMeasurementAggregateType,
        dailyActivityAggregateType,
        dailyRecoveryAggregateType,
        waterIntakeAggregateType;
import '../../../data/repositories/sync/sync_repository.dart';
import '../../../data/repositories/sync/sync_status.dart';
import '../../../data/services/local/pending_handover_secret_store.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/scroll_into_view.dart';
import '../../core/shell/sync_now_section.dart';
import '../../core/theme.dart';
import 'sync_view_model.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({
    required this.sync,
    required this.isOnline,
    required this.accountId,
    required this.apiOrigin,
    this.isWriter = true,
    this.onBecameWriter,
    this.isScopeActive,
    this.synchronize,
    this.syncStatus,
    super.key,
  });

  final MobileSyncActions sync;

  /// Synchronisiert wie „Jetzt synchronisieren“ unter Mehr; ohne Wert fehlt
  /// die Zeile. Danach lädt die Seite Übergabe und Konflikte neu.
  final Future<SyncRunReport> Function({bool takeOverWriting})? synchronize;

  /// Stand für die Fußnote „Zuletzt synchronisiert … · x ausstehend“.
  final ValueListenable<SyncStatus>? syncStatus;
  final bool isOnline;
  final String accountId;
  final String apiOrigin;

  /// Ob dieses Gerät das eingetragene Schreibgerät ist. Nur dann kann es die
  /// Übergabe starten. `null`, solange die Rolle noch nicht geklärt ist.
  final bool? isWriter;

  /// Wird nach einer erfolgreichen Übernahme gerufen: Dieses Gerät ist dann
  /// das Schreibgerät.
  final VoidCallback? onBecameWriter;
  final bool Function()? isScopeActive;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  late final SyncViewModel _model;
  final _handoverId = TextEditingController();
  final _oneTimeCode = TextEditingController();
  final _sourceClientId = TextEditingController();
  final _revision = TextEditingController();
  final _expiresAtUtc = TextEditingController();
  final _transferBundle = TextEditingController();
  bool _showAdvancedHandoverFields = false;
  bool _showHandoverDetails = false;
  HandoverTransferBundle? _parsedTransferBundle;
  Timer? _expiryTimer;
  DateTime? _watchedExpiry;
  DateTime? _reachedExpiry;

  /// Status und Fehler stehen oben. Ein neuer Fehler scrollt dorthin, wenn
  /// die Meldung außer Sicht ist; Statusmeldungen scrollen nicht, damit
  /// Details und Knöpfe einer Aktion weiter unten im Bild bleiben.
  final _messagesKey = GlobalKey();
  int _shownMessageCount = 0;

  /// Das erste, automatische Laden beim Öffnen gibt keine Haptik.
  bool _initialLoad = true;

  /// Gesetzt, wenn eine Aktion schon selbst Rückmeldung gegeben hat.
  bool _quietMessage = false;

  /// Nur der Gerätewechsel selbst zeigt den Spinner im Bestätigen-Knopf.
  bool _completing = false;

  @override
  void initState() {
    super.initState();
    _model = SyncViewModel(
      sync: widget.sync,
      isOnline: widget.isOnline,
      expectedAccountId: widget.accountId,
      expectedApiOrigin: widget.apiOrigin,
      isScopeActive: widget.isScopeActive,
    )..load();
    _model.addListener(_scheduleExpiryRebuild);
    _model.addListener(_reportNewMessage);
  }

  /// Macht eine neue Status- oder Fehlermeldung spürbar und für VoiceOver
  /// hörbar; ein Fehler außer Sicht wird ins Bild gescrollt. Fehler beim
  /// ersten Laden bleiben ohne Haptik, weil sie nicht aus einer eigenen
  /// Aktion stammen. Neu ist jede Meldung mit neuem Zähler, auch derselbe
  /// Text nach einem erneuten Versuch.
  void _reportNewMessage() {
    final fromInitialLoad = _initialLoad;
    if (!_model.isLoading) _initialLoad = false;
    final count = _model.messageCount;
    if (count == _shownMessageCount) return;
    _shownMessageCount = count;
    final error = _model.errorMessage;
    final message = error ?? _model.statusMessage;
    if (message == null || _quietMessage || !mounted) return;
    final isError = error != null;
    if (!fromInitialLoad) {
      unawaited(isError ? GainerHaptics.error() : GainerHaptics.confirm());
    }
    unawaited(gainerAnnounce(context, message, assertive: isError));
    if (isError) {
      scrollIntoViewAfterFrame(
        this,
        _messagesKey,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
  }

  /// The expiry is otherwise only evaluated while building, so a handover
  /// that runs out while the screen is open would keep offering its actions.
  void _scheduleExpiryRebuild() {
    final expiry = _model.pendingHandover?.expiresAtUtc;
    if (expiry == _watchedExpiry) return;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _watchedExpiry = expiry;
    if (expiry == null) return;
    final remaining = expiry.toUtc().difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero || remaining > handoverMaxLifetime) return;
    _expiryTimer = Timer(remaining, () {
      if (!mounted) return;
      setState(() => _reachedExpiry = expiry);
    });
  }

  /// [_reachedExpiry] covers the timer firing slightly before the wall clock
  /// passes the expiry.
  bool _hasElapsed(DateTime expiry, {bool legacyCap = false}) =>
      expiry == _reachedExpiry ||
      (legacyCap
          ? isHandoverExpiryElapsed(expiry)
          : !expiry.toUtc().isAfter(DateTime.now().toUtc()));

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _model.removeListener(_scheduleExpiryRebuild);
    _model.removeListener(_reportNewMessage);
    _model.dispose();
    _handoverId.dispose();
    _oneTimeCode.dispose();
    _sourceClientId.dispose();
    _revision.dispose();
    _expiresAtUtc.dispose();
    _transferBundle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _model,
    builder: (context, _) => GainerScaffold(
      title: 'Sync & Gerät',
      onRefresh: _model.load,
      trailing: [?_selectionToolbarButton()],
      children: [
        KeyedSubtree(
          key: _messagesKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_model.errorMessage case final message?)
                _Message(message: message, isError: true),
              if (_model.statusMessage case final message?)
                _Message(message: message, isError: false),
            ],
          ),
        ),
        // Dieselbe Aktion und derselbe Name wie unter Mehr; den Stand der
        // Seite lädt Ziehen zum Aktualisieren neu.
        if (widget.synchronize case final run?)
          SyncNowSection(
            header: 'Synchronisierung',
            online: widget.isOnline,
            status: widget.syncStatus,
            synchronize: ({bool takeOverWriting = false}) async {
              try {
                return await run(takeOverWriting: takeOverWriting);
              } finally {
                if (mounted) unawaited(_model.load());
              }
            },
          ),
        const SizedBox(height: GainerSpacing.l),
        ..._handoverSections(context),
        const SizedBox(height: GainerSpacing.l),
        ..._conflictSection(context),
      ],
    ),
  );

  List<Widget> _handoverSections(BuildContext context) {
    final pending = _model.pendingHandover;
    if (pending == null) {
      return [
        GainerGroupedSection(
          header: 'Gerätewechsel',
          footer: 'Nur ein Gerät kann Daten ändern. Starte den Wechsel auf dem alten Gerät.',
          children: [
            // Bei großer Schrift oder schmalem Gerät steht der Wert unter
            // dem Titel, damit keiner von beiden mitten im Wort umbricht.
            if (MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
                MediaQuery.sizeOf(context).width < 360)
              GainerListRow(
                key: const ValueKey('sync-writer-status'),
                title: 'Aktives Gerät',
                leadingIcon: CupertinoIcons.device_phone_portrait,
                subtitle: _writerLabel,
              )
            else
              GainerListRow(
                key: const ValueKey('sync-writer-status'),
                title: 'Aktives Gerät',
                leadingIcon: CupertinoIcons.device_phone_portrait,
                value: _writerLabel,
              ),
            GainerListRow(
              title: 'Dieses Gerät ablösen',
              subtitle: switch (widget.isWriter) {
                true => null,
                false => 'Nur auf dem aktiven Gerät möglich. Wechsle unten mit dem Wechselcode von dort.',
                null => null,
              },
              leadingIcon: CupertinoIcons.arrow_2_squarepath,
              showChevron: widget.isWriter != false,
              enabled:
                  widget.isWriter != false &&
                  _model.isOnline &&
                  !_model.isBusy &&
                  !_model.isLoading,
              onTap: _confirmAndBegin,
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        ..._receiveHandoverSections(context),
      ];
    }
    return _pendingHandoverSections(context, pending);
  }

  String get _writerLabel => switch (widget.isWriter) {
    true => 'Dieses Gerät',
    false => 'Anderes Gerät',
    null => 'Wird geprüft …',
  };

  List<Widget> _conflictSection(BuildContext context) {
    if (_model.isLoading) {
      return [
        const GainerGroupedSection(
          header: 'Sync-Konflikte',
          children: [
            Padding(
              padding: EdgeInsets.all(GainerSpacing.m),
              child: Center(child: CupertinoActivityIndicator()),
            ),
          ],
        ),
      ];
    }
    return [
      GainerGroupedSection(
        header: 'Sync-Konflikte',
        footer: _model.isSelecting
            ? '${_model.selectedConflictIds.length} von ${_model.conflicts.length} ausgewählt'
            : null,
        children: _model.conflicts.isEmpty
            ? const [GainerListRow(title: 'Keine ungelösten Konflikte')]
            : _conflictRows(),
      ),
      if (_model.isSelecting && _model.conflicts.isNotEmpty) ..._bulkActions(),
    ];
  }

  /// „Auswählen“ und „Auswahl beenden“ stehen wie im Trainings-Tab in der
  /// Toolbar; ohne Konflikte gibt es nichts auszuwählen.
  Widget? _selectionToolbarButton() {
    if (_model.isLoading || _model.conflicts.isEmpty) return null;
    if (_model.isSelecting) {
      return GainerToolbarButton(
        key: const ValueKey('sync-select-done'),
        icon: CupertinoIcons.xmark,
        semanticLabel: 'Auswahl beenden',
        onPressed: _model.stopSelecting,
      );
    }
    return GainerToolbarButton(
      key: const ValueKey('sync-select-start'),
      icon: CupertinoIcons.checkmark_circle,
      semanticLabel: 'Auswählen',
      onPressed: _model.isBusy ? null : _model.startSelecting,
    );
  }

  List<Widget> _conflictRows() => [
    if (_model.isSelecting)
      GainerListRow(
        key: const ValueKey('sync-select-all'),
        title: _model.allSelected ? 'Auswahl aufheben' : 'Alle auswählen',
        leadingIcon: CupertinoIcons.checkmark_circle,
        onTap: _model.toggleSelectAll,
      ),
    for (final conflict in _model.conflicts) _conflictRow(conflict),
  ];

  List<Widget> _bulkActions() {
    final enabled = !_model.isBusy && widget.isOnline;
    return [
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('sync-force-selected'),
        label: 'Lokalen Stand erzwingen',
        icon: CupertinoIcons.arrow_up_circle,
        // Überschreibt den Serverstand: destruktiv, keine zweite gefüllte
        // Kapsel neben „Gerätewechsel bestätigen“.
        variant: GainerPillVariant.destructive,
        expand: true,
        onPressed: enabled && _model.forceableSelection.isNotEmpty
            ? () => _confirmForce(_model.forceableSelection)
            : null,
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerPillButton(
        key: const ValueKey('sync-accept-selected'),
        label: 'Serverstand übernehmen',
        icon: CupertinoIcons.cloud_download,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: enabled && _model.acceptableSelection.isNotEmpty
            ? () => _confirmAccept(_model.acceptableSelection)
            : null,
      ),
    ];
  }

  List<Widget> _pendingHandoverSections(
    BuildContext context,
    PendingHandoverRecord pending,
  ) => switch (pending.phase) {
    'sourceBeginPending' => [
      GainerGroupedSection(
        header: 'Gerätewechsel',
        footer:
            'Änderungen auf diesem Gerät bleiben bis zum Abschluss angehalten.',
        children: [
          GainerListRow(
            title: 'Übergabe fortsetzen',
            leadingIcon: CupertinoIcons.arrow_right_circle,
            showChevron: true,
            enabled: _model.isOnline && !_model.isBusy,
            onTap: _begin,
          ),
        ],
      ),
    ],
    'sourceBegan' => [
      ..._handoverCodeSections(context, pending),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        children: [
          GainerListRow(
            title: 'Übergabe abbrechen',
            leadingIcon: CupertinoIcons.xmark_circle,
            isDestructive: true,
            enabled: _model.isOnline && !_model.isBusy,
            onTap: _confirmAndCancel,
          ),
        ],
      ),
    ],
    'targetCompletePending' => _targetCompletePendingSections(pending),
    _ => const [
      _Footnote(
        'Für dieses Gerät liegt ein Übergabeschritt vor, den die App nicht sicher zuordnen kann. Das aktive Gerät bleibt unverändert.',
        warning: true,
      ),
    ],
  };

  List<Widget> _targetCompletePendingSections(PendingHandoverRecord pending) {
    final expiry = pending.expiresAtUtc;
    final expired = expiry != null && _hasElapsed(expiry, legacyCap: true);
    return [
      GainerGroupedSection(
        header: 'Übernahme',
        footer: expired
            ? 'Die Übernahme ist abgelaufen. Fortsetzen prüft sie erneut, Freigeben erst nach einer Serverprüfung.'
            : 'Gespeichert; lässt sich nach Abbruch oder Neustart fortsetzen.',
        children: [
          GainerListRow(
            title: 'Übernahme fortsetzen',
            leadingIcon: CupertinoIcons.arrow_right_circle,
            showChevron: true,
            enabled: _model.isOnline && !_model.isBusy,
            onTap: _resumeTargetHandover,
          ),
          if (expired)
            GainerListRow(
              title: 'Nach Serverprüfung lokal freigeben',
              leadingIcon: CupertinoIcons.checkmark_seal,
              showChevron: true,
              enabled: _model.isOnline && !_model.isBusy,
              onTap: _recoverExpiredTargetHandover,
            ),
        ],
      ),
    ];
  }

  List<Widget> _receiveHandoverSections(BuildContext context) => [
    GainerGroupedSection(
      // Als Kennung kurz genug (Spec 4.3); die Fußnote erklärt den Weg.
      header: 'Hierher wechseln',
      footer: 'Kopiere den Wechselcode auf dem alten Gerät. Gainer prüft, ob er zu deinem Konto gehört.',
      children: [
        GainerListRow(
          title: 'Wechselcode einfügen',
          subtitle: switch (_parsedTransferBundle) {
            final bundle? =>
              'Erkannt: Gerät ${bundle.sourceClientId} · gültig bis '
                  '${formatGermanDateTime(bundle.expiresAtUtc, relative: false)}',
            null => null,
          },
          leadingIcon: CupertinoIcons.doc_on_clipboard,
          enabled: !_model.isBusy,
          onTap: _pasteAndParseTransferBundle,
        ),
        // Text- und Einzelfelder sind nur für Sonderfälle nötig.
        GainerListRow(
          key: const ValueKey('sync-handover-advanced'),
          title: _showAdvancedHandoverFields
              ? 'Manuelle Eingabe ausblenden'
              : 'Manuell eingeben (erweitert)',
          leadingIcon: CupertinoIcons.slider_horizontal_3,
          onTap: () => setState(
            () => _showAdvancedHandoverFields = !_showAdvancedHandoverFields,
          ),
        ),
        if (_showAdvancedHandoverFields) ...[
          _bundlePasteField(context),
          _field(context, _handoverId, 'Übergabe-ID'),
          _field(context, _oneTimeCode, 'Einmalcode', obscure: true),
          _field(context, _sourceClientId, 'Quellgerät-ID'),
          _field(
            context,
            _revision,
            'Eingefrorene Revision',
            keyboard: TextInputType.number,
          ),
          _field(context, _expiresAtUtc, 'Ablaufzeit (UTC, ISO 8601)'),
        ],
      ],
    ),
    const SizedBox(height: GainerSpacing.l),
    // Erst mit vollständigen Übergabedaten bestätigbar, sonst gäbe es nur
    // einen Formatfehler ohne Hinweis, was fehlt.
    ListenableBuilder(
      listenable: Listenable.merge([
        _handoverId,
        _oneTimeCode,
        _sourceClientId,
        _revision,
        _expiresAtUtc,
      ]),
      builder: (context, _) => GainerPillButton(
        key: const ValueKey('sync-confirm-handover'),
        label: 'Gerätewechsel bestätigen',
        expand: true,
        isLoading: _completing,
        onPressed: !_model.isOnline || _model.isBusy || !_hasHandoverData
            ? null
            : _confirmAndComplete,
      ),
    ),
  ];

  bool get _hasHandoverData => [
    _handoverId,
    _oneTimeCode,
    _sourceClientId,
    _revision,
    _expiresAtUtc,
  ].every((field) => field.text.trim().isNotEmpty);

  List<Widget> _handoverCodeSections(
    BuildContext context,
    PendingHandoverRecord pending,
  ) {
    final expiry = pending.expiresAtUtc;
    final expired = expiry == null || _hasElapsed(expiry);
    return [
      GainerGroupedSection(
        header: expired ? 'Übergabe abgelaufen' : 'Übergabe bereit',
        footer: expired
            ? 'Der Einmalcode gilt nicht mehr. Brich die Übergabe ab und starte sie neu.'
            : 'Nur mit deinem neuen Gerät teilen. Der Einmalcode ist geheim und läuft bald ab.',
        children: [
          GainerListRow(
            title: 'Wechselcode kopieren',
            leadingIcon: CupertinoIcons.doc_on_doc,
            enabled: !_model.isBusy && !expired,
            onTap: _confirmAndCopyBundle,
          ),
          _copyRow(
            'Einmalcode',
            pending.oneTimeCode,
            secret: true,
            enabled: !expired,
          ),
          if (expiry != null)
            GainerListRow(
              title: 'Gültig bis',
              value: formatGermanDateTime(expiry),
            ),
          // Einzelwerte braucht nur, wer die Daten von Hand überträgt.
          GainerListRow(
            key: const ValueKey('sync-handover-details'),
            title: _showHandoverDetails
                ? 'Einzelwerte ausblenden'
                : 'Einzelwerte anzeigen (erweitert)',
            leadingIcon: CupertinoIcons.slider_horizontal_3,
            onTap: () =>
                setState(() => _showHandoverDetails = !_showHandoverDetails),
          ),
          if (_showHandoverDetails) ...[
            _copyRow('Übergabe-ID', pending.handoverId),
            _copyRow('Quellgerät-ID', pending.sourceClientId),
            _copyRow(
              'Eingefrorene Revision',
              pending.frozenRevision?.toString(),
            ),
            _copyRow(
              'Ablaufzeit UTC',
              pending.expiresAtUtc?.toUtc().toIso8601String(),
            ),
          ],
        ],
      ),
    ];
  }

  Widget _bundlePasteField(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoTextField(
      controller: _transferBundle,
      placeholder: 'Wechselcode als Text',
      maxLines: 5,
      minLines: 3,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      padding: const EdgeInsets.all(GainerSpacing.m),
      decoration: const BoxDecoration(),
    );
  }

  GainerListRow _copyRow(
    String label,
    String? value, {
    bool secret = false,
    bool enabled = true,
  }) {
    final canReveal = secret && value != null && enabled;
    return GainerListRow(
      title: label,
      value: _copyValueText(value, secret: secret),
      showChevron: canReveal,
      onTap: canReveal && !_model.isBusy ? () => _revealCode(value) : null,
    );
  }

  String _copyValueText(String? value, {required bool secret}) {
    if (value == null) return 'Nicht verfügbar';
    return secret ? '••••••••' : value;
  }

  Widget _conflictRow(LocalConflictRecord conflict) {
    final info = _model.resourceInfos[conflict.conflictId];
    final selected = _model.selectedConflictIds.contains(conflict.conflictId);
    final selecting = _model.isSelecting;
    // Im Auswahlmodus ist die Zeile eine Auswahlzeile: Haken rechts und für
    // VoiceOver „ausgewählt“.
    return GainerListRow(
      key: ValueKey('sync-conflict-${conflict.conflictId}'),
      title: _conflictTitle(conflict, info?.title),
      subtitle:
          '${_conflictReason(conflict)} · ${_formatDate(conflict.createdAtUtc)}',
      leadingIcon: CupertinoIcons.exclamationmark_triangle,
      showChevron: !selecting,
      selected: selecting ? selected : null,
      enabled: selecting || (!_model.isBusy && widget.isOnline),
      onTap: selecting
          ? () => _model.toggleSelection(conflict.conflictId)
          : () => _showConflictActions(conflict, info?.title),
    );
  }

  Future<void> _showConflictActions(
    LocalConflictRecord conflict,
    String? title,
  ) async {
    final id = conflict.conflictId;
    final discards = _model.discardsLocal(id);
    final action = await showGainerActionSheet<_ConflictAction>(
      context: context,
      title: _conflictTitle(conflict, title),
      groups: [
        [
          if (_model.canForce(id))
            const GainerSheetAction(
              label: 'Lokalen Stand erzwingen',
              icon: CupertinoIcons.arrow_up_circle,
              value: _ConflictAction.force,
              hint: 'Ersetzt wartende Änderungen durch den lokalen Stand',
            ),
          // Kennt der Server den Eintrag nicht, gibt es keinen Serverstand,
          // sondern nur das Verwerfen.
          if (discards)
            const GainerSheetAction(
              label: 'Verwerfen',
              icon: CupertinoIcons.trash,
              value: _ConflictAction.discard,
              destructive: true,
            )
          else if (_model.hasServerState(id))
            const GainerSheetAction(
              label: 'Serverstand nutzen',
              icon: CupertinoIcons.cloud_download,
              value: _ConflictAction.server,
              destructive: true,
            ),
          if (_model.canRetry(id))
            const GainerSheetAction(
              label: 'Lokale Änderung erneut senden',
              icon: CupertinoIcons.arrow_up_circle,
              value: _ConflictAction.retry,
            ),
        ],
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _ConflictAction.force:
        await _confirmForce([id]);
      case _ConflictAction.server:
        await _confirmAccept([id]);
      case _ConflictAction.discard:
        await _confirmDiscard(id);
      case _ConflictAction.retry:
        await _confirmRetry(conflict);
    }
  }

  String _conflictTitle(LocalConflictRecord conflict, String? title) =>
      '${_aggregateLabel(conflict.aggregateType)} · ${title ?? _shortId(conflict.aggregateId)}';

  String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

  String _formatDate(DateTime value) => formatGermanDate(value);

  String _conflictReason(LocalConflictRecord conflict) =>
      switch (conflict.code) {
        'active_workout_exists' => 'Ein anderes Training war noch aktiv',
        'validation_failed' =>
          conflict.aggregateType == 'workout' ||
                  conflict.aggregateType == 'training-plan'
              ? 'Übung oder Plan fehlt auf dem Server'
              : 'Der Server hat die Daten abgelehnt',
        'stale_base_version' ||
        'version_conflict' => 'Auf dem Server gibt es eine neuere Version',
        'resource_not_found' => 'Auf dem Server nicht gefunden',
        _ => 'Der Server hat die Änderung abgelehnt',
      };

  Future<void> _confirmAndBegin() async {
    if (!await _confirm(
          title: 'Dieses Gerät ablösen?',
          message: 'Änderungen auf diesem Gerät werden angehalten. Nach dem Wechsel kann nur das neue Gerät Daten ändern.',
          confirmLabel: 'Übergabe starten',
        ) ||
        !mounted) {
      return;
    }
    await _begin();
  }

  Future<void> _begin() async {
    final result = await _model.beginHandover();
    if (!mounted || result == null) return;
    await _showNotice(
      'Dein Einmalcode',
      'Er wird nur jetzt angezeigt und steckt im Wechselcode. Tippe danach auf „Wechselcode kopieren“ und füge ihn nur auf deinem neuen Gerät ein.\n\n${result.oneTimeCode}',
    );
  }

  Future<void> _confirmAndCancel() async {
    if (!await _confirm(
          title: 'Übergabe abbrechen?',
          message: 'Dieses Gerät kann danach wieder Daten ändern. Der Einmalcode wird ungültig.',
          confirmLabel: 'Übergabe abbrechen',
          destructive: true,
        ) ||
        !mounted) {
      return;
    }
    await _model.cancelHandover();
  }

  Future<void> _confirmAndComplete() async {
    if (!await _confirm(
          title: 'Gerätewechsel bestätigen?',
          message: 'Dieses Gerät wird zum aktiven Gerät. Das bisherige kann danach keine Daten mehr ändern.',
          confirmLabel: 'Übernehmen',
          destructive: true,
        ) ||
        !mounted) {
      return;
    }
    final expiry = DateTime.tryParse(_expiresAtUtc.text.trim());
    if (expiry == null ||
        !RegExp(
          r'(?:Z|\+00:00)$',
          caseSensitive: false,
        ).hasMatch(_expiresAtUtc.text.trim())) {
      _model.reportInputError('Ablaufzeit bitte im ISO-8601-Format eingeben.');
      return;
    }
    setState(() => _completing = true);
    final CompleteSyncHandoverResponse? result;
    try {
      result = await _model.completeHandover(
        handoverId: _handoverId.text,
        oneTimeCode: _oneTimeCode.text,
        sourceClientId: _sourceClientId.text,
        frozenRevision: _revision.text,
        expiresAtUtc: expiry,
      );
    } finally {
      if (mounted) setState(() => _completing = false);
    }
    // Der Einmalcode ist verbraucht: Nichts davon darf stehen bleiben.
    _afterCompletion(result);
  }

  Future<void> _recoverExpiredTargetHandover() async {
    if (await _model.recoverExpiredTargetHandover() == true) {
      widget.onBecameWriter?.call();
    }
  }

  Future<void> _resumeTargetHandover() async =>
      _afterCompletion(await _model.resumeTargetHandover());

  void _afterCompletion(CompleteSyncHandoverResponse? result) {
    if (result == null) return;
    widget.onBecameWriter?.call();
    if (mounted) _clearHandoverInput();
  }

  void _clearHandoverInput() {
    _handoverId.clear();
    _oneTimeCode.clear();
    _sourceClientId.clear();
    _revision.clear();
    _expiresAtUtc.clear();
    _transferBundle.clear();
    setState(() => _parsedTransferBundle = null);
  }

  Future<void> _parseTransferBundle() async {
    try {
      final bundle = _model.parseTransferBundle(_transferBundle.text);
      setState(() => _parsedTransferBundle = bundle);
      _handoverId.text = bundle.handoverId;
      _oneTimeCode.text = bundle.oneTimeCode;
      _sourceClientId.text = bundle.sourceClientId;
      _revision.text = bundle.frozenRevision.toString();
      _expiresAtUtc.text = bundle.expiresAtUtc.toIso8601String();
      _model.reportStatus(
        'Wechselcode ist gültig. Prüfe die Details und bestätige den Gerätewechsel.',
      );
    } catch (_) {
      setState(() => _parsedTransferBundle = null);
      _model.reportInputError(
        'Wechselcode ungültig, abgelaufen oder für ein anderes Konto bestimmt.',
      );
    }
  }

  Future<void> _pasteAndParseTransferBundle() async {
    // Ohne sichtbares Textfeld liest jeder Tipp die Zwischenablage neu; ein
    // ungültiger früherer Inhalt bliebe sonst unsichtbar hängen.
    if (!_showAdvancedHandoverFields || _transferBundle.text.trim().isEmpty) {
      try {
        final clipboard = await Clipboard.getData('text/plain');
        if (!mounted) return;
        final contents = clipboard?.text;
        if (contents == null || contents.isEmpty) {
          _model.reportInputError(
            'In der Zwischenablage wurde kein Wechselcode gefunden.',
          );
          return;
        }
        _transferBundle.text = contents;
      } catch (_) {
        _model.reportInputError('Zwischenablage kann nicht gelesen werden.');
        return;
      }
    }
    await _parseTransferBundle();
  }

  Future<void> _confirmAndCopyBundle() async {
    if (!await _confirm(
          title: 'Wechselcode kopieren?',
          message: 'Er enthält einen kurzlebigen Einmalcode und wird in die Zwischenablage kopiert; dort kann er anderen Apps zugänglich sein.',
          confirmLabel: 'Kopieren',
        ) ||
        !mounted) {
      return;
    }
    final bundle = _model.createTransferBundle();
    if (bundle == null) return;
    final copied = await copyWithFeedback(context, bundle);
    if (!copied || !mounted) return;
    // copyWithFeedback hat Haptik und Ansage schon gegeben.
    _quietMessage = true;
    _model.reportStatus(
      'Wechselcode kopiert. Füge ihn nur auf deinem neuen Gerät ein.',
    );
    _quietMessage = false;
  }

  Future<void> _confirmForce(List<String> ids) async {
    final many = ids.length > 1;
    final confirmed = await _confirm(
      title: many
          ? 'Lokalen Stand für ${ids.length} Einträge erzwingen?'
          : 'Lokalen Stand erzwingen?',
      message:
          'Wartende Änderungen ${many ? 'dieser Einträge werden' : 'dieses Eintrags werden'} durch den aktuellen lokalen Stand ersetzt und gesendet. Der Serverstand ${many ? 'dieser Einträge wird' : 'dieses Eintrags wird'} dabei überschrieben. Gelöschte Einträge bleiben gelöscht. Danach startet ein Sync.',
      confirmLabel: 'Erzwingen',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _model.forceLocalStates(ids);
  }

  Future<void> _confirmAccept(List<String> ids) async {
    final many = ids.length > 1;
    final confirmed = await _confirm(
      title: many
          ? 'Serverstand für ${ids.length} Einträge übernehmen?'
          : 'Serverstand übernehmen?',
      message:
          'Die ausstehenden lokalen Änderungen ${many ? 'dieser Einträge werden' : 'dieses Eintrags werden'} verworfen und durch den letzten Serverstand ersetzt.',
      confirmLabel: 'Serverstand nutzen',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _model.acceptServerVersions(ids);
  }

  Future<void> _confirmDiscard(String id) async {
    final confirmed = await _confirm(
      title: 'Eintrag verwerfen?',
      message: 'Der Server lehnt diesen Eintrag dauerhaft ab und kennt ihn nicht. Er wird auf diesem Gerät gelöscht.',
      confirmLabel: 'Verwerfen',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _model.acceptServerVersions([id]);
  }

  Future<void> _confirmRetry(LocalConflictRecord conflict) async {
    final confirmed = await _confirm(
      title: 'Lokale Änderung erneut senden?',
      message: 'Die ausstehende lokale Änderung wird mit einer neuen sicheren Änderungs-ID gegen die aktuelle Serverversion gesendet. Der Vorgang kann erneut abgelehnt werden.',
      confirmLabel: 'Erneut senden',
    );
    if (!confirmed || !mounted) return;
    await _model.retryLocalVersion(conflict.conflictId);
  }

  Future<void> _revealCode(String code) => _showNotice(
    'Einmalcode anzeigen',
    'Teile diesen Code nur mit deinem neuen Gerät.\n\n$code',
  );

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async =>
      await showGainerStackedDialog<bool>(
        context: context,
        title: title,
        message: message,
        actions: [
          GainerDialogAction<bool>(
            label: confirmLabel,
            value: true,
            destructive: destructive,
          ),
          const GainerDialogAction<bool>(label: 'Zurück', value: false),
        ],
      ) ??
      false;

  Future<void> _showNotice(String title, String message) async {
    await showGainerStackedDialog<bool>(
      context: context,
      title: title,
      message: message,
      actions: const [
        GainerDialogAction<bool>(label: 'Schließen', value: true),
      ],
    );
  }

  Widget _field(
    BuildContext context,
    TextEditingController controller,
    String label, {
    bool obscure = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoTextField(
      controller: controller,
      placeholder: label,
      obscureText: obscure,
      keyboardType: keyboard,
      autocorrect: false,
      autofillHints: const [],
      textInputAction: TextInputAction.next,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.s,
      ),
      decoration: const BoxDecoration(),
    );
  }

  String _aggregateLabel(String type) => switch (type) {
    'workout' => 'Training',
    'training-plan' => 'Plan',
    'training-schedule' => 'Rhythmus',
    'custom-exercise' => 'Übung',
    'daily-check-in' => 'Check-in',
    'nutrition-day' => 'Ernährung',
    'cardio-session' => 'Cardio',
    waterIntakeAggregateType => 'Wasser',
    dailyActivityAggregateType => 'Aktivität',
    dailyRecoveryAggregateType => 'Erholung',
    bodyMeasurementAggregateType => 'Körpermaße',
    'body-goal' => 'Körperziel',
    _ => 'Eintrag',
  };
}

enum _ConflictAction { force, server, discard, retry }

/// Hinweis unter den Abschnitten; eine Warnung trägt das Dreieck in
/// Warnfarbe (Spec 3.4).
class _Footnote extends StatelessWidget {
  const _Footnote(this.text, {this.warning = false});
  final String text;
  final bool warning;

  static const _padding = EdgeInsets.fromLTRB(
    GainerSpacing.m,
    GainerSpacing.xs,
    GainerSpacing.m,
    GainerSpacing.xs,
  );

  @override
  Widget build(BuildContext context) {
    if (warning) return GainerWarningText(text, padding: _padding);
    return Padding(
      padding: _padding,
      child: Text(
        text,
        style: GainerTypography.label.copyWith(
          color: GainerDesign.colorsOf(context).secondaryText,
        ),
      ),
    );
  }
}

/// Status- oder Fehlermeldung oben. Fehler stehen in Rot mit dem Achteck
/// (Spec 3.4). Haptik und Ansage gibt der Screen selbst
/// (`_reportNewMessage`), deshalb hier nicht `GainerErrorText`.
class _Message extends StatelessWidget {
  const _Message({required this.message, required this.isError});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.body.copyWith(
      color: isError ? colors.destructive : colors.primaryText,
    );
    final text = Text(message, textAlign: TextAlign.center, style: style);
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.s),
      child: isError ? _withErrorGlyph(context, text, style) : text,
    );
  }

  Widget _withErrorGlyph(BuildContext context, Widget text, TextStyle style) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: GainerGlyphIcon(
              GainerGlyph.error,
              size: GainerDesign.glyph(context, 18),
              color: style.color,
            ),
          ),
          const SizedBox(width: GainerSpacing.xs),
          Flexible(child: text),
        ],
      ),
    );
  }
}
