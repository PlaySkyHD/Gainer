import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/sync/sync_status.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/sharing/share_link.dart';
import '../../../domain/models/sharing/share_link_cardio.dart';
import '../../../domain/models/sharing/share_link_heart_rate.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../week_review/week_review_view_model.dart' show formatWeekRange;
import 'share_link_feature.dart';

/// Texte des Teilen-Sheets, die Tests und andere Screens wiederfinden.
abstract final class ShareLinkTexts {
  static const offline = 'Ohne Verbindung nicht möglich.';
  static const pending = 'Noch nicht gesendete Änderungen fehlen im Link.';
  static const publicNote =
      'Jeder mit dem Link sieht die Seite ohne Konto und kann ihn '
      'weitergeben. Die Seite zeigt den Stand von jetzt. Du kannst den Link '
      'jederzeit beenden.';
  static const onlyNow =
      'Gainer zeigt den Link nur jetzt. Beenden kannst du ihn unter Mehr › '
      'Daten & Sync › Geteilte Links.';
  static const _retrySoon = 'Bitte gleich noch einmal versuchen.';
  static const workoutMissing =
      'Das Training ist noch nicht beim Server. $_retrySoon';
  static const dayMissing = 'Der Tag ist noch nicht beim Server. $_retrySoon';
  static const dayEmpty =
      'An diesem Tag gibt es nichts zu teilen: kein Training, keine '
      'Einträge, kein Wasser und keine Aktivität.';
  static const periodMissing =
      'Die Daten sind noch nicht beim Server. $_retrySoon';
  static const cardioMissing =
      'Die Einheit oder ihre Strecke ist noch nicht beim Server. $_retrySoon';
  static const routeHidden =
      'Start und Ziel sind auf der Strecke immer auf 200 m verdeckt.';

  /// Unter „Körpergewicht“ bei Training und Tag, deren feste Zeile „Energie“
  /// nennt: Eine Schätzung verrät das Gewicht und fehlt ohne es (#930).
  static const estimatedEnergyHidden =
      'Ohne Körpergewicht fehlt auch geschätzte Energie.';
  static const periodEmpty = 'In diesem Zeitraum gibt es nichts zu teilen.';
  static const limitReached =
      'Du hast 50 aktive Links. Beende einen unter Mehr › Geteilte Links.';
  static const rateLimited =
      'Gerade zu viele Links erstellt. Bitte später noch einmal.';
  static const tooLarge =
      'Zu viele Inhalte für einen Link. Blende Notizen oder Mahlzeiten aus.';
  static const periodTooLarge =
      'Zu viele Inhalte für einen Link. Blende die Eiweißquellen aus.';
  static const cardioTooLarge =
      'Zu viele Inhalte für einen Link. Blende die Notizen aus.';
  static const failed = 'Der Link konnte nicht erstellt werden.';
  static const untilRevoked = 'Gültig bis du ihn beendest';
}

/// Teilen-Sheet eines beendeten Trainings, Kopf etwa
/// „Krafttraining · Push A · Di., 8. Dez.“.
Future<void> showWorkoutShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required Workout workout,
}) {
  final heading = [
    ShareLinkKind.workout.label,
    workout.title.trim(),
    formatGermanWeekdayDate(workout.startedAtUtc, today: feature.clock()),
  ].where((part) => part.isNotEmpty).join(' · ');
  return showShareLinkSheet(
    context,
    feature: feature,
    target: ShareLinkTarget.workout(workout.workoutId),
    heading: heading,
  );
}

/// Teilen-Sheet eines Ernährungstags ([localDate] `yyyy-MM-dd`), Kopf etwa
/// „Tag · Di., 8. Dez.“.
Future<void> showDayShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required String localDate,
}) {
  final day = formatGermanWeekdayDate(
    DateTime.parse(localDate),
    today: feature.clock(),
  );
  return showShareLinkSheet(
    context,
    feature: feature,
    target: ShareLinkTarget.day(localDate),
    heading: '${ShareLinkKind.day.label} · $day',
  );
}

/// Teilen-Sheet einer abgeschlossenen Woche ab [monday], Kopf etwa
/// „Woche · 30. Nov.–6. Dez.“.
Future<void> showWeekShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required LocalDay monday,
}) {
  final period = formatWeekRange(monday, today: LocalDay.of(feature.clock()));
  return showShareLinkSheet(
    context,
    feature: feature,
    target: ShareLinkTarget.week(monday.toIso()),
    heading: '${ShareLinkKind.week.label} · $period',
  );
}

/// Teilen-Sheet eines abgeschlossenen Monats, Kopf etwa
/// „Monat · November 2026“; [month] ist ein beliebiger Tag des Monats.
Future<void> showMonthShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required LocalDay month,
}) {
  final first = LocalDay(month.year, month.month, 1);
  return showShareLinkSheet(
    context,
    feature: feature,
    target: ShareLinkTarget.month(first.toIso()),
    heading:
        '${ShareLinkKind.month.label} · '
        '${formatGermanMonthYear(first.toDateTime())}',
  );
}

/// Teilen-Sheet einer Cardio-Einheit mit Strecke oder Distanz (#844), Kopf
/// etwa „Cardio · Laufen · Di., 8. Dez.“. Die feste Zeile nennt, was die
/// Einheit hat (`cardioShareContents`); mit Strecke nennt ein Hinweis das
/// Verdecken von Start und Ziel. Den Schalter „Puls“ gibt es nur mit
/// Pulsdaten.
Future<void> showCardioShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required CardioSession session,
}) {
  final heading = [
    ShareLinkKind.cardio.label,
    session.activityType.label,
    formatGermanWeekdayDate(session.startedAtUtc, today: feature.clock()),
  ].join(' · ');
  final route = session.trackRecorded;
  return showShareLinkSheet(
    context,
    feature: feature,
    target: ShareLinkTarget.cardio(session.sessionId),
    heading: heading,
    options: ShareLinkSheetOptions(
      fixedContents: cardioShareContents(session),
      hint: route ? ShareLinkTexts.routeHidden : null,
      heartRateAvailable: cardioSessionHasHeartRate(session),
    ),
  );
}

/// Eigenes Sheet wie `showGainerSheet`, aber Wischen und Tippen auf den
/// Hintergrund achten auf den `PopScope`: Während der Anfrage bleibt es
/// offen.
Future<void> showShareLinkSheet(
  BuildContext context, {
  required ShareLinkFeature feature,
  required ShareLinkTarget target,
  required String heading,
  ShareLinkSheetOptions options = const ShareLinkSheetOptions(),
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (_) => GainerSwipeToDismiss(
      respectPopScope: true,
      child: GainerSheetFrame(
        child: ShareLinkSheet(
          feature: feature,
          target: target,
          heading: heading,
          options: options,
        ),
      ),
    ),
  );
}

/// Was der Aufrufer über das Geteilte schon weiß.
@immutable
class ShareLinkSheetOptions {
  const ShareLinkSheetOptions({
    this.fixedContents,
    this.hint,
    this.heartRateAvailable,
  });

  /// Feste Zeile statt [ShareLinkKind.fixedContents].
  final String? fixedContents;

  /// Hinweis unter den Inhalten, etwa zum Verdecken der Strecke.
  final String? hint;

  /// Ob es Pulsdaten gibt; ohne Wert fragt das Sheet
  /// [ShareLinkFeature.heartRateAvailable].
  final bool? heartRateAvailable;
}

/// Inhalte und Gültigkeit wählen, Link erstellen und danach teilen,
/// kopieren oder ansehen. Beim Öffnen stößt das Sheet den Sync an.
class ShareLinkSheet extends StatefulWidget {
  const ShareLinkSheet({
    required this.feature,
    required this.target,
    required this.heading,
    this.options = const ShareLinkSheetOptions(),
    super.key,
  });

  final ShareLinkFeature feature;
  final ShareLinkTarget target;
  final String heading;
  final ShareLinkSheetOptions options;

  @override
  State<ShareLinkSheet> createState() => _ShareLinkSheetState();
}

class _ShareLinkSheetState extends State<ShareLinkSheet> {
  final _name = TextEditingController();
  late ShareLinkContents _contents;
  ShareLinkExpiry _expiry = ShareLinkExpiry.thirtyDays;

  /// Sync beim Öffnen; „Link erstellen“ wartet darauf. Wirft nie.
  Future<void>? _sync;
  bool _synced = false;

  /// Der Schalter „Puls“ erscheint erst, wenn das Gerät eine Pulsreihe
  /// kennt; ohne ihn sendet das Sheet Puls aus.
  bool _heartRateAvailable = false;

  /// Läuft die Anfrage, nimmt das Sheet keinen zweiten Tipp an und bleibt
  /// offen.
  bool _busy = false;
  ShareLinkFailure? _failure;
  CreatedShareLink? _created;
  String? _actionError;

  bool get _online => widget.feature.repository.online;
  ShareLinkKind get _kind => widget.target.kind;

  /// Der Server hat zum Tag bzw. Zeitraum nichts; ein neuer Versuch hilft
  /// erst, wenn sich der Sync-Stand ändert.
  bool get _empty => _isEmpty(_failure);

  static bool _isEmpty(ShareLinkFailure? failure) =>
      failure == ShareLinkFailure.emptyDay ||
      failure == ShareLinkFailure.emptyPeriod;

  /// Lokale Änderungen, die der Server noch nicht hat. Solange es sie gibt,
  /// kann ein Tag dort leer erscheinen, auf dem Gerät aber nicht. Konflikte
  /// zählen nicht: Ein neuer Versuch löst sie nicht, das tut nur der Nutzer.
  bool get _pendingChanges => widget.feature.syncStatus.value.pendingCount > 0;

  @override
  void initState() {
    super.initState();
    _contents = _kind.defaultContents;
    widget.feature.syncStatus.addListener(_onSyncStatus);
    if (_online) _sync = _synchronize();
    _loadHeartRate();
  }

  @override
  void didUpdateWidget(covariant ShareLinkSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feature.syncStatus != widget.feature.syncStatus) {
      oldWidget.feature.syncStatus.removeListener(_onSyncStatus);
      widget.feature.syncStatus.addListener(_onSyncStatus);
    }
  }

  @override
  void dispose() {
    widget.feature.syncStatus.removeListener(_onSyncStatus);
    _name.dispose();
    super.dispose();
  }

  /// Ändert sich der Sync-Stand, kann der Server den Tag inzwischen kennen:
  /// „Nichts zu teilen“ gilt dann nicht mehr, ein neuer Versuch ist möglich.
  void _onSyncStatus() {
    if (mounted && _empty) setState(() => _failure = null);
  }

  Future<void> _loadHeartRate() async {
    if (!_kind.hasHeartRate) return;
    if (widget.options.heartRateAvailable case final known?) {
      _heartRateAvailable = known;
      return;
    }
    final available = widget.feature.heartRateAvailable;
    if (available == null) return;
    var result = false;
    try {
      result = await available(widget.target);
    } catch (_) {
      // Ohne lesbare Pulsreihe bleibt der Schalter verborgen und Puls aus.
    }
    if (mounted && result) setState(() => _heartRateAvailable = true);
  }

  Future<void> _synchronize() async {
    try {
      await widget.feature.synchronize();
    } catch (_) {
      // Ohne Sync bleibt der Hinweis auf offene Änderungen stehen.
    }
    if (mounted) setState(() => _synced = true);
  }

  Future<void> _create() async {
    // Der Zustand wechselt vor dem ersten `await`: Ein zweiter Tipp sieht
    // ihn schon und erstellt keinen zweiten Link.
    if (_busy || !_online) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await _sync;
      final created = await widget.feature.repository.create(
        ShareLinkDraft(
          target: widget.target,
          expiry: _expiry,
          contents: _contents.copyWith(
            heartRate: _heartRateAvailable && _contents.heartRate,
          ),
          displayName: _name.text,
        ),
      );
      if (mounted) setState(() => _created = created);
    } on ShareLinkException catch (error) {
      // Mit ungesendeten Änderungen ist der Tag nur beim Server leer: wie
      // „noch nicht beim Server“ behandeln, ein neuer Versuch bleibt möglich.
      final failure = _isEmpty(error.failure) && _pendingChanges
          ? ShareLinkFailure.notFound
          : error.failure;
      if (mounted) setState(() => _failure = failure);
    } catch (_) {
      if (mounted) setState(() => _failure = ShareLinkFailure.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(Uri url) async {
    setState(() => _actionError = null);
    try {
      await widget.feature.share.shareUrl(url);
    } catch (_) {
      if (mounted) {
        setState(
          () => _actionError = 'Das Teilen-Sheet konnte nicht geöffnet werden.',
        );
      }
    }
  }

  Future<void> _open(Uri url) async {
    setState(() => _actionError = null);
    try {
      await widget.feature.externalUrls.openExternalUrl(url);
    } catch (_) {
      if (mounted) {
        setState(
          () => _actionError = 'Die Seite konnte nicht geöffnet werden.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    return PopScope<Object?>(
      canPop: !_busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GainerSheetHeader(
            title: widget.heading,
            leading: GainerToolbarButton(
              key: const ValueKey('share-link-close'),
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                GainerSpacing.xs,
                GainerSpacing.m,
                GainerSpacing.m,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: created == null ? _form() : _result(created),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _form() => [
    _contentsSection(),
    const SizedBox(height: GainerSpacing.l),
    _expirySection(),
    const SizedBox(height: GainerSpacing.l),
    GainerGroupedSection(
      children: [
        GainerTextFieldRow(
          label: 'Anzeigename (optional)',
          controller: _name,
          fieldKey: const ValueKey('share-link-display-name'),
          inputFormatters: const [
            Utf16LengthLimitingFormatter(shareLinkDisplayNameMaxLength),
          ],
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.s),
    const _Note(ShareLinkTexts.publicNote),
    const SizedBox(height: GainerSpacing.l),
    ValueListenableBuilder<SyncStatus>(
      valueListenable: widget.feature.syncStatus,
      builder: (context, status, _) => _pendingNote(status),
    ),
    GainerPillButton(
      key: const ValueKey('share-link-create'),
      label: 'Link erstellen',
      isLoading: _busy,
      expand: true,
      // Ein leerer Tag ohne ungesendete Änderungen bleibt leer: kein Versuch,
      // der nicht klappen kann, bis sich der Sync-Stand ändert.
      onPressed: _online && !_empty ? _create : null,
    ),
    ..._createStatus(),
  ];

  Widget _contentsSection() => GainerGroupedSection(
    header: 'Inhalte',
    footer: widget.options.hint,
    children: [
      GainerListRow(
        key: const ValueKey('share-link-fixed'),
        title: widget.options.fixedContents ?? _kind.fixedContents,
        leadingIcon: CupertinoIcons.checkmark_alt,
      ),
      // Woche und Monat zeigen keine Notizen; ihr Mahlzeitenschalter heißt
      // „Eiweißquellen“ und steht vorn, weil er an ist.
      if (_kind.hasNotes)
        _toggle(
          'share-link-notes',
          'Notizen',
          _contents.notes,
          (value) => _contents.copyWith(notes: value),
        )
      else
        _mealsToggle(),
      if (_kind.hasBodyWeight)
        _toggle(
          'share-link-body-weight',
          'Körpergewicht',
          _contents.bodyWeight,
          (value) => _contents.copyWith(bodyWeight: value),
          subtitle: _kind.namesUnitEnergy
              ? ShareLinkTexts.estimatedEnergyHidden
              : null,
        ),
      if (_kind == ShareLinkKind.day) _mealsToggle(),
      if (_heartRateAvailable)
        _toggle(
          'share-link-heart-rate',
          'Puls',
          _contents.heartRate,
          (value) => _contents.copyWith(heartRate: value),
        ),
    ],
  );

  /// „Mahlzeiten“ beim Tag, „Eiweißquellen“ bei Woche und Monat.
  Widget _mealsToggle() => _toggle(
    'share-link-meals',
    _kind.mealsLabel ?? 'Mahlzeiten',
    _contents.meals,
    (value) => _contents.copyWith(meals: value),
  );

  /// Zeile mit Schalter; VoiceOver liest Titel, Untertitel und Zustand als ein
  /// Element.
  Widget _toggle(
    String key,
    String title,
    bool value,
    ShareLinkContents Function(bool value) apply, {
    String? subtitle,
  }) => GainerListRow(
    key: ValueKey(key),
    title: title,
    subtitle: subtitle,
    trailing: GainerSwitch(
      value: value,
      onChanged: _busy
          ? null
          : (value) => setState(() => _contents = apply(value)),
    ),
  );

  Widget _expirySection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(
          GainerSpacing.m - GainerSpacing.xxs,
          0,
          GainerSpacing.m - GainerSpacing.xxs,
          GainerSpacing.xs,
        ),
        child: GainerSectionHeader(title: 'Gültig'),
      ),
      GainerSegmentedControl<ShareLinkExpiry>(
        key: const ValueKey('share-link-expiry'),
        semanticsGroupLabel: 'Gültig',
        options: {
          for (final expiry in ShareLinkExpiry.values) expiry: expiry.label,
        },
        value: _expiry,
        onChanged: (value) {
          if (!_busy) setState(() => _expiry = value);
        },
      ),
    ],
  );

  /// Erst nach dem Sync beim Öffnen: Was dann noch offen ist, fehlt im Link.
  Widget _pendingNote(SyncStatus status) {
    if (!_synced || status.pendingCount + status.conflictCount == 0) {
      return const SizedBox.shrink();
    }
    return const Padding(
      padding: EdgeInsets.only(bottom: GainerSpacing.s),
      child: _Note(ShareLinkTexts.pending, key: ValueKey('share-link-pending')),
    );
  }

  List<Widget> _createStatus() {
    if (!_online) {
      return const [
        SizedBox(height: GainerSpacing.s),
        _Note(ShareLinkTexts.offline, key: ValueKey('share-link-offline')),
      ];
    }
    final failure = _failure;
    if (failure == null) return const [];
    return [
      GainerErrorText(
        _failureText(failure),
        key: const ValueKey('share-link-error'),
        padding: const EdgeInsets.only(top: GainerSpacing.s),
      ),
    ];
  }

  String _failureText(ShareLinkFailure failure) => switch (failure) {
    ShareLinkFailure.offline => ShareLinkTexts.offline,
    ShareLinkFailure.notFound => switch (_kind) {
      ShareLinkKind.workout => ShareLinkTexts.workoutMissing,
      ShareLinkKind.day => ShareLinkTexts.dayMissing,
      ShareLinkKind.week || ShareLinkKind.month => ShareLinkTexts.periodMissing,
      ShareLinkKind.cardio => ShareLinkTexts.cardioMissing,
    },
    ShareLinkFailure.emptyDay => ShareLinkTexts.dayEmpty,
    ShareLinkFailure.emptyPeriod => ShareLinkTexts.periodEmpty,
    ShareLinkFailure.limitReached => ShareLinkTexts.limitReached,
    ShareLinkFailure.rateLimited => ShareLinkTexts.rateLimited,
    ShareLinkFailure.tooLarge => switch (_kind) {
      ShareLinkKind.workout || ShareLinkKind.day => ShareLinkTexts.tooLarge,
      ShareLinkKind.week ||
      ShareLinkKind.month => ShareLinkTexts.periodTooLarge,
      ShareLinkKind.cardio => ShareLinkTexts.cardioTooLarge,
    },
    ShareLinkFailure.invalid ||
    ShareLinkFailure.failed => ShareLinkTexts.failed,
  };

  List<Widget> _result(CreatedShareLink link) {
    final expires = link.expiresAt;
    final url = link.url;
    return [
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('share-link-url'),
            title: url.toString(),
            subtitle: expires == null
                ? ShareLinkTexts.untilRevoked
                : 'Gültig bis '
                      '${formatGermanDate(expires, today: widget.feature.clock())}',
            leadingIcon: CupertinoIcons.link,
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('share-link-share'),
        label: 'Teilen …',
        icon: CupertinoIcons.square_arrow_up,
        expand: true,
        onPressed: () => _share(url),
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerPillButton(
        key: const ValueKey('share-link-copy'),
        label: 'Kopieren',
        icon: CupertinoIcons.doc_on_doc,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: () => copyWithFeedback(context, url.toString()),
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerPillButton(
        key: const ValueKey('share-link-open'),
        label: 'Seite ansehen',
        icon: CupertinoIcons.compass,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: () => _open(url),
      ),
      if (_actionError case final message?)
        GainerErrorText(
          message,
          key: const ValueKey('share-link-action-error'),
          padding: const EdgeInsets.only(top: GainerSpacing.s),
        ),
      const SizedBox(height: GainerSpacing.m),
      const _Note(ShareLinkTexts.onlyNow),
    ];
  }
}

/// Hinweis in Sekundärtext auf der Flucht der Fußnoten gruppierter Karten.
class _Note extends StatelessWidget {
  const _Note(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: Text(
        text,
        style: GainerTypography.footnote.copyWith(color: colors.secondaryText),
      ),
    );
  }
}

/// Begrenzt den Text auf [maxLength] UTF-16-Einheiten wie der Server, ohne ein
/// Zeichen (Emoji, Akzent) zu zerteilen. `LengthLimitingTextInputFormatter`
/// zählt Zeichen und ließe 40 Emoji zu, die der Server ablehnt.
///
/// Gekürzt wird nur der eingefügte Teil; Text davor und danach und der Cursor
/// bleiben. Wie unter iOS üblich darf markierter Text einer laufenden
/// Komposition (Pinyin, Romaji) die Grenze kurz überschreiten, gekürzt wird
/// nach ihrem Abschluss.
class Utf16LengthLimitingFormatter extends TextInputFormatter {
  const Utf16LengthLimitingFormatter(this.maxLength);

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final composing = newValue.composing;
    if (newValue.text.length <= maxLength ||
        (composing.isValid && !composing.isCollapsed)) {
      return newValue;
    }
    final before = oldValue.text;
    final after = newValue.text;
    // Der Text einer eben beendeten Komposition war noch nicht begrenzt: Er
    // zählt wie eingefügt, auch wenn das Beenden den Text nicht ändert.
    final composed = oldValue.composing;
    final open = composed.isValid && !composed.isCollapsed;
    var prefix = _commonPrefix(before, after);
    if (open) prefix = math.min(prefix, composed.start);
    var suffix = _commonSuffix(before, after, prefix);
    if (open) suffix = math.min(suffix, before.length - composed.end);
    final inserted = after.substring(prefix, after.length - suffix);
    final room = maxLength - (after.length - inserted.length);
    // Ist schon der Text ohne Einfügung zu lang (von außen gesetzt), bleibt
    // der Anfang.
    if (room < 0) return _collapsedAtEnd(_fit(after, maxLength));
    final kept = _fit(inserted, room);
    return TextEditingValue(
      text:
          after.substring(0, prefix) +
          kept +
          after.substring(after.length - suffix),
      selection: TextSelection.collapsed(offset: prefix + kept.length),
    );
  }

  /// Die ersten ganzen Zeichen von [text], die in [room] Einheiten passen.
  static String _fit(String text, int room) {
    final kept = StringBuffer();
    for (final character in text.characters) {
      if (kept.length + character.length > room) break;
      kept.write(character);
    }
    return kept.toString();
  }

  static TextEditingValue _collapsedAtEnd(String text) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  /// Gemeinsamer Anfang in Einheiten, ohne ein Surrogatpaar zu teilen.
  static int _commonPrefix(String a, String b) {
    final limit = math.min(a.length, b.length);
    var length = 0;
    while (length < limit && a.codeUnitAt(length) == b.codeUnitAt(length)) {
      length++;
    }
    if (length > 0 && _isHighSurrogate(b.codeUnitAt(length - 1))) length--;
    return length;
  }

  /// Gemeinsames Ende hinter [prefix], ohne ein Surrogatpaar zu teilen.
  static int _commonSuffix(String a, String b, int prefix) {
    final limit = math.min(a.length, b.length) - prefix;
    var length = 0;
    while (length < limit &&
        a.codeUnitAt(a.length - 1 - length) ==
            b.codeUnitAt(b.length - 1 - length)) {
      length++;
    }
    if (length > 0 && _isLowSurrogate(b.codeUnitAt(b.length - length))) {
      length--;
    }
    return length;
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
}
