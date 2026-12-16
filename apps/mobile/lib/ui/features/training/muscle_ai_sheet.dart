import 'package:flutter/cupertino.dart';

import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../../../data/repositories/training/muscle_suggestion_service.dart';
import '../../../data/services/api/api_client.dart';
import '../../../domain/models/training/muscle_ai.dart';
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';
import 'body_map.dart';
import 'muscle_map_widgets.dart';

/// Ermittelt die Muskeln einer Übung im Dialog mit der KI. Liefert den
/// übernommenen Vorschlag oder `null`.
Future<MuscleAiSuggestion?> showMuscleAiSheet(
  BuildContext context, {
  required MuscleSuggestionService service,
  required String name,
  required ExerciseKind kind,
  String? notes,
  AiConsentRepository? consent,
}) {
  return showGainerSheet<MuscleAiSuggestion>(
    context: context,
    heightFactor: 0.85,
    builder: (_) => _MuscleAiSheet(
      service: service,
      name: name,
      kind: kind,
      notes: notes,
      consent: consent,
    ),
  );
}

/// Höchstlänge einer eigenen Antwort, wie der Server sie prüft (UTF-16).
const _maxAnswerLength = 300;

/// Verständliche Meldung für Fehler der KI-Anfrage.
String muscleAiErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.code) {
      'daily_budget_exhausted' =>
        'Das Tageslimit für KI-Anfragen ist erreicht. Morgen geht es wieder.',
      'network_error' => 'Keine Verbindung. Die KI braucht Internet.',
      aiConsentRequiredCode =>
        'Erlaube zuerst die KI-Auswertung unter Mehr → Datenschutz.',
      _ =>
        'Die KI ist gerade nicht erreichbar. Versuche es gleich noch einmal.',
    };
  }
  return 'Die KI hat keine brauchbare Antwort geliefert. Versuche es noch einmal.';
}

class _MuscleAiSheet extends StatefulWidget {
  const _MuscleAiSheet({
    required this.service,
    required this.name,
    required this.kind,
    this.notes,
    this.consent,
  });

  final MuscleSuggestionService service;
  final String name;
  final ExerciseKind kind;
  final String? notes;

  /// Fragt erneut nach der KI-Zustimmung, wenn der Server sie vermisst.
  final AiConsentRepository? consent;

  @override
  State<_MuscleAiSheet> createState() => _MuscleAiSheetState();
}

class _MuscleAiSheetState extends State<_MuscleAiSheet> {
  final _turns = <MuscleAiTurn>[];
  final _answerController = TextEditingController();
  MuscleAiReply? _reply;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  /// [renewed]: Die Zustimmung wurde gerade erneut erteilt; ein zweites
  /// `ai_consent_required` fragt nicht noch einmal.
  Future<void> _ask({bool renewed = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reply = await widget.service.suggest(
        name: widget.name,
        kind: widget.kind,
        notes: widget.notes,
        turns: List.unmodifiable(_turns),
      );
      if (!mounted) return;
      setState(() => _reply = reply);
    } catch (error) {
      if (!mounted) return;
      if (!renewed && widget.consent != null && isAiConsentRequired(error)) {
        // Kein Ladekreis hinter dem Dialog.
        setState(() => _loading = false);
        await _renewConsent();
        return;
      }
      setState(() => _error = muscleAiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Zustimmung erneut erfragen: danach genau eine Wiederholung, sonst
  /// schließt das Sheet ohne Vorschlag.
  Future<void> _renewConsent() async {
    final granted = await renewAiConsent(context, widget.consent);
    if (!mounted) return;
    if (granted) {
      await _ask(renewed: true);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _answer(String question, String answer) {
    final text = answer.trim();
    if (text.isEmpty) return;
    if (GainerLengthHint.isOverLimit(text.length, _maxAnswerLength)) return;
    _turns.add(MuscleAiTurn(question: question, answer: text));
    _answerController.clear();
    _ask();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Muskeln mit KI'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(GainerSpacing.m),
            children: _content(context),
          ),
        ),
      ],
    );
  }

  List<Widget> _content(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final intro = Text(
      '„${widget.name}“',
      textAlign: TextAlign.center,
      style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
    );
    if (_loading) {
      return [
        intro,
        const SizedBox(height: GainerSpacing.l),
        const Center(child: CupertinoActivityIndicator()),
        const SizedBox(height: GainerSpacing.s),
        Text(
          'Die KI überlegt …',
          textAlign: TextAlign.center,
          style: GainerTypography.caption.copyWith(color: colors.secondaryText),
        ),
      ];
    }
    if (_error case final message?) {
      return [
        intro,
        const SizedBox(height: GainerSpacing.m),
        Text(
          message,
          key: const ValueKey('muscle-ai-error'),
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.destructive),
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('muscle-ai-retry'),
          label: 'Erneut versuchen',
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: _ask,
        ),
      ];
    }
    return switch (_reply) {
      MuscleAiQuestion(:final question, :final options) => [
        intro,
        const SizedBox(height: GainerSpacing.m),
        GainerCard(
          child: Text(
            question,
            key: const ValueKey('muscle-ai-question'),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        GainerGroupedSection(
          children: [
            for (final (index, option) in options.indexed)
              GainerListRow(
                key: ValueKey('muscle-ai-option-$index'),
                title: option,
                showChevron: true,
                onTap: () => _answer(question, option),
              ),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        CupertinoTextField(
          key: const ValueKey('muscle-ai-answer'),
          controller: _answerController,
          placeholder: 'Oder eigene Antwort',
          placeholderStyle: GainerTypography.body.copyWith(
            color: colors.placeholderText,
          ),
          style: GainerTypography.body.copyWith(color: colors.primaryText),
          minLines: 1,
          maxLines: 4,
          textInputAction: TextInputAction.send,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(GainerRadii.field),
          ),
          onSubmitted: (value) => _answer(question, value),
        ),
        ListenableBuilder(
          listenable: _answerController,
          builder: (context, _) {
            // Wie der Server nach Trim in UTF-16-Einheiten; zu lange Antworten
            // bleiben stehen, nur Senden ist gesperrt.
            final count = serverTextLength(_answerController.text);
            final tooLong = GainerLengthHint.isOverLimit(
              count,
              _maxAnswerLength,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GainerLengthHint(
                  key: const ValueKey('muscle-ai-answer-length'),
                  count: count,
                  limit: _maxAnswerLength,
                ),
                const SizedBox(height: GainerSpacing.xs),
                GainerPillButton(
                  key: const ValueKey('muscle-ai-send'),
                  label: 'Antworten',
                  expand: true,
                  onPressed: tooLong
                      ? null
                      : () => _answer(question, _answerController.text),
                ),
              ],
            );
          },
        ),
      ],
      final MuscleAiSuggestion suggestion => _suggestion(
        suggestion,
        intro,
        colors,
      ),
      null => [intro],
    };
  }

  List<Widget> _suggestion(
    MuscleAiSuggestion suggestion,
    Widget intro,
    GainerColors colors,
  ) {
    if (suggestion.hasNoKnownMuscles) {
      return [
        intro,
        const SizedBox(height: GainerSpacing.m),
        Text(
          _unknownOnlyMessage,
          key: const ValueKey('muscle-ai-unknown'),
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      ];
    }
    final MuscleAiSuggestion(:primary, :secondary, :explanation) = suggestion;
    return [
      intro,
      const SizedBox(height: GainerSpacing.m),
      GainerCard(
        child: Center(
          child: SizedBox(
            height: 200,
            child: BodyMap(
              fills: roleFills(
                primary,
                secondary,
                colors,
                highContrast: MediaQuery.highContrastOf(context),
              ),
              semanticLabel:
                  'Vorschlag: Primär ${_names(primary)}, '
                  'Sekundär ${_names(secondary)}',
            ),
          ),
        ),
      ),
      const SizedBox(height: GainerSpacing.xs),
      GainerGroupedSection(
        footer: explanation.isEmpty ? null : explanation,
        children: [
          GainerListRow(
            key: const ValueKey('muscle-ai-primary'),
            title: 'Primär',
            value: _names(primary),
          ),
          GainerListRow(
            key: const ValueKey('muscle-ai-secondary'),
            title: 'Sekundär',
            value: _names(secondary),
          ),
        ],
      ),
      if (suggestion.hasUnknownMuscles)
        Text(
          _someUnknownMessage,
          key: const ValueKey('muscle-ai-some-unknown'),
          style: GainerTypography.caption.copyWith(color: colors.secondaryText),
        ),
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('muscle-ai-apply'),
        label: 'Übernehmen',
        expand: true,
        onPressed: () => Navigator.of(context).pop(_reply),
      ),
      const SizedBox(height: GainerSpacing.xs),
      Text(
        'Du kannst die Muskeln danach im Editor noch anpassen.',
        textAlign: TextAlign.center,
        style: GainerTypography.caption.copyWith(color: colors.secondaryText),
      ),
    ];
  }

  static const _unknownOnlyMessage =
      'Die KI hat nur Muskeln vorgeschlagen, die diese App-Version noch nicht '
      'kennt. Aktualisiere die App oder wähle die Muskeln selbst.';
  static const _someUnknownMessage =
      'Einige vorgeschlagene Muskeln kennt diese App-Version noch nicht. '
      'Sie werden nicht übernommen.';

  static String _names(List<Muscle> muscles) => muscles.isEmpty
      ? 'Keine'
      : muscles.map((muscle) => muscle.label).join(', ');
}
