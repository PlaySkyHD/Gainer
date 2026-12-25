import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../body/check_in_format.dart';

/// Werte von heute aus Check-in und Apple Health als Kacheln im 2er-Raster
/// (Spec 9.1): Schritte, Schlaf, Ruhepuls und HRV. Ab Textgröße 1,5 steht
/// jede Kachel in voller Breite, damit Kennung und Anzeige nicht umbrechen.
class CalendarCheckInTiles extends StatelessWidget {
  const CalendarCheckInTiles({required this.tiles, super.key});

  final List<CalendarCheckInTile> tiles;

  /// Ab dieser Textgröße eine Kachel je Zeile.
  static const singleColumnFrom = 1.5;

  @override
  Widget build(BuildContext context) {
    final single =
        MediaQuery.textScalerOf(context).scale(1) >= singleColumnFrom;
    const gap = GainerSpacing.panelGap;
    if (single) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(height: gap),
            tiles[i],
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: gap),
          // Gleich hohe Kacheln je Zeile; eine einzelne bleibt halb breit.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: gap),
                Expanded(
                  child: i + 1 < tiles.length
                      ? tiles[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Teil einer Anzeige: Zahl mit Einheit („7“ „h“).
typedef CalendarReadoutPart = ({String value, String? unit});

/// Eine Kachel: Kennung, Anzeige in `readoutM` mit Einheit und darunter die
/// Herkunft, wenn sie bekannt ist („aus Apple Health“). Ein Tipp öffnet den
/// Check-in; VoiceOver liest die Kachel als ein Element.
class CalendarCheckInTile extends StatelessWidget {
  const CalendarCheckInTile({
    required this.kennung,
    required this.parts,
    required this.spoken,
    this.source,
    this.semanticsName,
    this.onTap,
    super.key,
  });

  /// Schritte; [fromHealth] heißt live aus Apple Health gelesen.
  factory CalendarCheckInTile.steps(
    int steps, {
    required bool fromHealth,
    VoidCallback? onTap,
  }) {
    final value = formatStepCount(steps);
    return CalendarCheckInTile(
      key: const ValueKey('calendar-tile-steps'),
      kennung: 'Schritte',
      parts: [(value: value, unit: null)],
      spoken: value,
      source: _sourceOf(fromHealth: fromHealth),
      onTap: onTap,
    );
  }

  /// Schlaf in Stunden und Minuten: „7 h 18 min“.
  factory CalendarCheckInTile.sleep(
    int minutes, {
    required bool fromHealth,
    VoidCallback? onTap,
  }) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return CalendarCheckInTile(
      key: const ValueKey('calendar-tile-sleep'),
      kennung: 'Schlaf',
      parts: [
        if (hours > 0) (value: '$hours', unit: 'h'),
        if (rest > 0 || hours == 0) (value: '$rest', unit: 'min'),
      ],
      spoken: [
        if (hours > 0) hours == 1 ? '1 Stunde' : '$hours Stunden',
        if (rest > 0 || hours == 0) rest == 1 ? '1 Minute' : '$rest Minuten',
      ].join(' '),
      source: _sourceOf(fromHealth: fromHealth),
      onTap: onTap,
    );
  }

  /// Ruhepuls in Schlägen pro Minute.
  factory CalendarCheckInTile.restingHeartRate(
    int bpm, {
    required bool fromHealth,
    VoidCallback? onTap,
  }) => CalendarCheckInTile(
    key: const ValueKey('calendar-tile-resting-heart-rate'),
    kennung: 'Ruhepuls',
    parts: [(value: '$bpm', unit: 'bpm')],
    spoken: '$bpm Schläge pro Minute',
    source: _sourceOf(fromHealth: fromHealth),
    onTap: onTap,
  );

  /// Herzfrequenzvariabilität in Millisekunden; aus Apple Health ist sie SDNN.
  factory CalendarCheckInTile.hrv(
    int ms, {
    required bool fromHealth,
    VoidCallback? onTap,
  }) => CalendarCheckInTile(
    key: const ValueKey('calendar-tile-hrv'),
    kennung: fromHealth ? 'HRV (SDNN)' : 'HRV',
    parts: [(value: '$ms', unit: 'ms')],
    spoken: '$ms Millisekunden',
    source: _sourceOf(fromHealth: fromHealth),
    semanticsName: 'Herzfrequenzvariabilität',
    onTap: onTap,
  );

  static String? _sourceOf({required bool fromHealth}) =>
      fromHealth ? 'aus Apple Health' : null;

  final String kennung;
  final List<CalendarReadoutPart> parts;

  /// Wert für VoiceOver mit ausgeschriebener Einheit.
  final String spoken;
  final String? source;
  final VoidCallback? onTap;

  /// Gesprochene Fassung von [kennung]; ohne Wert die Kennung selbst.
  final String? semanticsName;

  String get semanticsLabel =>
      ['${semanticsName ?? kennung}: $spoken', ?source].join(', ');

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final panel = GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerKennung(kennung),
          const SizedBox(height: GainerSpacing.xs),
          Wrap(
            spacing: GainerSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              for (final part in parts)
                GainerReadout(
                  value: part.value,
                  unit: part.unit,
                  size: GainerReadoutSize.m,
                  semanticsLabel: spoken,
                ),
            ],
          ),
          if (source case final text?) ...[
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              text,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        container: true,
        label: semanticsLabel,
        excludeSemantics: true,
        child: panel,
      );
    }
    return GainerPressable(
      onTap: tap,
      semanticLabel: semanticsLabel,
      semanticHint: 'Check-in öffnen',
      minSize: 0,
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      child: panel,
    );
  }
}
