import 'package:flutter/cupertino.dart';

import '../components/components.dart';
import '../theme.dart';

/// Buchstaben am Anfang jedes Teils vor dem @ (getrennt durch `.`, `_`,
/// `-` oder `+`), höchstens zwei, in Versalien: „max.mustermann@…“ wird
/// „MM“. `null`, wenn die Adresse keinen Buchstaben enthält.
String? accountInitials(String email) {
  final local = email.split('@').first;
  final initials = [
    for (final part in local.split(RegExp(r'[._+\-]')))
      if (_firstLetter.firstMatch(part) case final match?)
        match.group(0)!.toUpperCase(),
  ];
  if (initials.isEmpty) return null;
  return initials.take(2).join();
}

final _firstLetter = RegExp(r'\p{L}', unicode: true);

/// Konto-Panel oben in Mehr (Spec 9.6): Initialen als Umkehrung im Quadrat
/// 48 × 48 (Radius 12), Adresse, Kontoart in `meta` und Chevron. Ein Tipp
/// öffnet „Persönliche Daten“ und hebt das Panel hervor.
class MoreAccountPanel extends StatelessWidget {
  const MoreAccountPanel({
    required this.email,
    required this.online,
    required this.onTap,
    super.key,
  });

  final String email;

  /// Angemeldetes Konto oder lokales Profil ohne Verbindung.
  final bool online;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerPressable(
      key: const ValueKey('more-account-card'),
      onTap: onTap,
      semanticHint: 'Öffnet Persönliche Daten',
      minSize: 0,
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      child: GainerCard(
        child: Row(
          children: [
            _InitialsTile(initials: accountInitials(email)),
            const SizedBox(width: GainerSpacing.s),
            Expanded(child: _texts(colors)),
            const SizedBox(width: GainerSpacing.xs),
            Icon(
              CupertinoIcons.chevron_forward,
              size: GainerDesign.glyph(context, 16),
              color: colors.control,
            ),
          ],
        ),
      ),
    );
  }

  Widget _texts(GainerColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          // Bei großer Schrift bricht die Adresse nach dem @ um statt mitten
          // im Namen; VoiceOver liest sie ohne das Umbruchzeichen.
          email.replaceFirst('@', '@​'),
          semanticsLabel: email,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
          softWrap: true,
        ),
        const SizedBox(height: 2),
        Text(
          online ? 'Angemeldetes Konto' : 'Lokales Profil',
          style: GainerTypography.meta.copyWith(color: colors.secondaryText),
        ),
      ],
    );
  }
}

/// Initialen in der Umkehrung (`accent`-Fläche, `onAccent`-Inhalt). Reiner
/// Schmuck: Die Adresse daneben trägt die Bedeutung, deshalb ohne Semantik
/// und ohne Textskalierung, damit das Quadrat nicht überläuft.
class _InitialsTile extends StatelessWidget {
  const _InitialsTile({required this.initials});

  final String? initials;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final text = initials;
    return ExcludeSemantics(
      child: Container(
        key: const ValueKey('more-account-initials'),
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
        ),
        child: text == null
            ? Icon(CupertinoIcons.person_fill, color: colors.onAccent)
            : Text(
                text,
                textScaler: TextScaler.noScaling,
                style: GainerTypography.titleMedium.copyWith(
                  color: colors.onAccent,
                ),
              ),
      ),
    );
  }
}
