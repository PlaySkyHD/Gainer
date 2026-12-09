import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/feedback/feedback_repository.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/feedback/feedback.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../dictation/dictation_controller.dart';

const feedbackPlaceholder =
    'Was ist passiert, wo tritt es auf, was hast du erwartet?';
const feedbackFootnote =
    'Bitte keine Gesundheitswerte wie Gewicht, Kalorien oder Mahlzeiten eintragen. Die App-Version wird mitgesendet. Admins sehen deinen Text und deine E-Mail. Gespeichert höchstens 180 Tage.';
const feedbackSentMessage = 'Danke, Feedback gesendet';
const feedbackOnlineRequired = 'Senden geht nur mit Verbindung.';

/// „Kein Bereich“ im Auswahl-Sheet; das Sheet kennt kein null als Wert.
const _noArea = '';

/// Formular „Feedback“ unter Mehr › Info: Art, optionaler Bereich und
/// Beschreibung mit Diktat. Ein Fehler beim Senden lässt den Text stehen.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({required this.repository, this.dictation, super.key});

  final FeedbackRepository repository;

  /// Diktat auf dem Gerät; ohne Plattform kein Diktat-Button.
  final DictationPlatform? dictation;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _text = TextEditingController();
  DictationController? _dictation;
  FeedbackCategory? _category;
  String? _area;

  /// Sperrt „Senden“ ab dem ersten Tipp bis zum Ergebnis.
  bool _sending = false;
  String? _error;
  int _errorCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.dictation case final platform?) {
      _dictation = DictationController(
        platform: platform,
        text: _text,
        maxLength: feedbackMaxLength,
      );
    }
  }

  @override
  void dispose() {
    _dictation?.dispose();
    _text.dispose();
    super.dispose();
  }

  bool get _canSend =>
      !_sending &&
      widget.repository.online &&
      _category != null &&
      _text.text.trim().isNotEmpty;

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // Eine laufende Aufnahme endet zuerst; gesendet wird der endgültige Text.
      await _dictation?.finish();
      final category = _category;
      final text = _text.text.trim();
      if (!mounted || category == null || text.isEmpty) return;
      final result = await widget.repository.submit(
        category: category,
        area: _area,
        text: text,
      );
      if (!mounted) return;
      if (result == FeedbackSubmitResult.sent) {
        unawaited(showGainerConfirmation(context, feedbackSentMessage));
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _error = _messageFor(result);
        _errorCount++;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static String _messageFor(FeedbackSubmitResult result) => switch (result) {
    FeedbackSubmitResult.offline =>
      'Keine Verbindung. Dein Text bleibt stehen, sende ihn später erneut.',
    FeedbackSubmitResult.rateLimited =>
      'Heute schon 10 Rückmeldungen gesendet, bitte morgen erneut.',
    FeedbackSubmitResult.invalid =>
      'Das Feedback wurde nicht angenommen. Prüfe Art und Beschreibung.',
    _ => 'Feedback konnte nicht gesendet werden. Versuche es später erneut.',
  };

  Future<void> _pickArea() async {
    final selected = await showGainerActionSheet<String>(
      context: context,
      title: 'Bereich',
      groups: [
        [
          for (final area in feedbackAreas)
            GainerSheetAction(
              label: area,
              icon: area == _area
                  ? CupertinoIcons.checkmark_alt
                  : CupertinoIcons.square_grid_2x2,
              value: area,
            ),
        ],
        [
          const GainerSheetAction(
            label: 'Kein Bereich',
            icon: CupertinoIcons.xmark,
            value: _noArea,
          ),
        ],
      ],
    );
    if (selected == null || !mounted) return;
    setState(() => _area = selected == _noArea ? null : selected);
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Feedback',
      children: [
        GainerGroupedSection(
          header: 'Art',
          children: [
            Padding(
              padding: const EdgeInsets.all(GainerSpacing.s),
              child: GainerSegmentedControl<FeedbackCategory>(
                key: const ValueKey('feedback-category'),
                semanticsGroupLabel: 'Art',
                options: {
                  for (final category in FeedbackCategory.values)
                    category: category.label,
                },
                value: _category,
                onChanged: (category) => setState(() => _category = category),
              ),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('feedback-area'),
              title: 'Bereich (optional)',
              value: _area ?? 'Keiner',
              showChevron: true,
              onTap: _sending ? null : _pickArea,
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        _withDictation(
          (dictation) => GainerGroupedSection(
            header: 'Beschreibung',
            footer: feedbackFootnote,
            children: [
              _FeedbackTextInput(controller: _text, dictation: dictation),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        _sendButton(),
        if (!widget.repository.online)
          const _Hint(feedbackOnlineRequired)
        else if (_error case final message?)
          GainerErrorText(
            message,
            occurrence: _errorCount,
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  Widget _withDictation(Widget Function(DictationController?) builder) {
    final dictation = _dictation;
    if (dictation == null) return builder(null);
    return ListenableBuilder(
      listenable: dictation,
      builder: (context, _) => builder(dictation),
    );
  }

  Widget _sendButton() => ListenableBuilder(
    listenable: _text,
    builder: (context, _) => GainerPillButton(
      key: const ValueKey('feedback-send'),
      label: 'Senden',
      icon: CupertinoIcons.paperplane,
      expand: true,
      isLoading: _sending,
      onPressed: _canSend ? _send : null,
    ),
  );
}

/// Beschreibung mit Zähler und Diktat-Button.
class _FeedbackTextInput extends StatelessWidget {
  const _FeedbackTextInput({required this.controller, required this.dictation});

  final TextEditingController controller;
  final DictationController? dictation;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final dictation = this.dictation;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.s,
        GainerSpacing.s,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CupertinoTextField.borderless(
            key: const ValueKey('feedback-text'),
            controller: controller,
            placeholder: feedbackPlaceholder,
            minLines: 4,
            maxLines: 12,
            inputFormatters: const [_Utf16LengthLimit(feedbackMaxLength)],
            keyboardType: TextInputType.multiline,
            padding: const EdgeInsets.only(
              top: GainerSpacing.xs,
              right: GainerSpacing.xs,
            ),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
            placeholderStyle: GainerTypography.body.copyWith(
              color: colors.placeholderText,
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          _CounterAndDictation(controller: controller, dictation: dictation),
          if (_dictationHint(dictation) case final message?)
            Padding(
              padding: const EdgeInsets.only(top: GainerSpacing.xs),
              child: Text(
                message,
                key: const ValueKey('feedback-dictation-message'),
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String? _dictationHint(DictationController? dictation) => switch (dictation) {
  DictationController(isListening: true) =>
    'Ich höre zu. Tippe auf „Fertig“, wenn du fertig bist.',
  DictationController(:final message?) => message,
  _ => null,
};

class _CounterAndDictation extends StatelessWidget {
  const _CounterAndDictation({
    required this.controller,
    required this.dictation,
  });

  final TextEditingController controller;
  final DictationController? dictation;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final dictation = this.dictation;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: GainerSpacing.s,
      runSpacing: GainerSpacing.xs,
      children: [
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final count = controller.text.length;
            return Text(
              '$count / $feedbackMaxLength',
              key: const ValueKey('feedback-counter'),
              semanticsLabel: '$count von $feedbackMaxLength Zeichen',
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            );
          },
        ),
        if (dictation != null) _DictationButton(dictation: dictation),
      ],
    );
  }
}

class _DictationButton extends StatelessWidget {
  const _DictationButton({required this.dictation});

  final DictationController dictation;

  @override
  Widget build(BuildContext context) {
    final listening = dictation.isListening;
    return GainerPillButton(
      key: const ValueKey('feedback-dictation'),
      label: listening ? 'Fertig' : 'Diktieren',
      icon: listening ? CupertinoIcons.stop_fill : CupertinoIcons.mic_fill,
      variant: GainerPillVariant.tonal,
      compact: true,
      onPressed: dictation.isStarting ? null : dictation.toggle,
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.s),
      child: Text(
        message,
        style: GainerTypography.footnote.copyWith(color: colors.secondaryText),
      ),
    );
  }
}

/// Begrenzt die Eingabe wie der Server auf UTF-16-Einheiten; Flutters
/// `maxLength` zählt Grapheme und ließe zu lange Texte mit Emoji durch.
class _Utf16LengthLimit extends TextInputFormatter {
  const _Utf16LengthLimit(this.limit);

  final int limit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length <= limit) return newValue;
    // Wie Flutters `maxLength`: Ein volles Feld verwirft weitere Eingaben,
    // statt das Textende abzuschneiden.
    if (oldValue.text.length >= limit) return oldValue;
    final text = limitUtf16Length(newValue.text, limit);
    final selection = newValue.selection;
    return TextEditingValue(
      text: text,
      selection: selection.copyWith(
        baseOffset: selection.baseOffset.clamp(0, text.length),
        extentOffset: selection.extentOffset.clamp(0, text.length),
      ),
    );
  }
}
