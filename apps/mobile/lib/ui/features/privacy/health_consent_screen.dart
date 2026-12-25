import 'package:flutter/cupertino.dart';

import '../../../data/repositories/privacy/health_consent_repository.dart';
import '../../../data/services/api/api_client.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart' show openPrivacyPolicy;
import '../../core/theme.dart';

const healthConsentTitle = 'Einwilligung Gesundheitsdaten';
const healthConsentIntro =
    'Gainer verarbeitet Gesundheitsdaten. Dafür brauchen wir deine '
    'ausdrückliche Einwilligung.';
const healthConsentCategoriesHeader = 'Welche Daten';
const healthConsentCategories =
    'Gewicht, Körpermaße, Körperfett, Schlaf, Ruhepuls, HRV, Herzfrequenz, '
    'Ernährung und Training.';
const healthConsentPurposeHeader = 'Wozu';
const healthConsentPurpose =
    'Nur für deine eigene Trainings- und Ernährungsauswertung.';
const healthConsentStorageHeader = 'Wo';
const healthConsentStorage = 'Auf diesem Gerät und auf dem Gainer-Server.';
const healthConsentRevocationHeader = 'Widerruf';
const healthConsentRevocation =
    'Du kannst die Einwilligung jederzeit unter Mehr → Datenschutz '
    'widerrufen. Dein Konto wird dann gesperrt und danach gelöscht.';
const healthConsentAdultsOnly = 'Gainer ist nur für Volljährige.';
const healthConsentPolicyLabel = 'Datenschutzerklärung';
const healthConsentGrantLabel = 'Einwilligen';
const healthConsentRetryLabel = 'Erneut versuchen';
const healthConsentDeclineLabel = 'Ablehnen';
const healthConsentOnlineRequired =
    'Online erforderlich: Die Einwilligung braucht eine Verbindung.';
const healthConsentSaveFailed =
    'Die Einwilligung konnte nicht gespeichert werden.';

/// Vollbild vor der Shell, solange laut Server die Einwilligung in die
/// Verarbeitung von Gesundheitsdaten fehlt. Nichts ist vorausgewählt:
/// „Einwilligen“ speichert am Server, „Ablehnen“ meldet ab.
class HealthConsentScreen extends StatefulWidget {
  const HealthConsentScreen({
    required this.consent,
    required this.decline,
    super.key,
  });

  final HealthConsentRepository consent;

  /// Meldet über den bestehenden Abmeldeweg ab; lokale Einträge bleiben.
  final Future<void> Function() decline;

  @override
  State<HealthConsentScreen> createState() => _HealthConsentScreenState();
}

class _HealthConsentScreenState extends State<HealthConsentScreen> {
  bool _granting = false;
  bool _declining = false;
  String? _error;
  int _attempts = 0;

  bool get _busy => _granting || _declining;

  Future<void> _grant() async {
    if (_busy) return;
    if (!widget.consent.online) {
      setState(() => _error = healthConsentOnlineRequired);
      return;
    }
    setState(() {
      _granting = true;
      _error = null;
      _attempts++;
    });
    try {
      await widget.consent.grant();
    } on Object catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _granting = false);
    }
  }

  static String _messageFor(Object error) => switch (error) {
    ApiException(code: 'network_error') => healthConsentOnlineRequired,
    _ => healthConsentSaveFailed,
  };

  Future<void> _decline() async {
    if (_busy) return;
    setState(() {
      _declining = true;
      _error = null;
    });
    try {
      await widget.decline();
    } finally {
      if (mounted) setState(() => _declining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final offline = !widget.consent.online;
    return GainerScaffold(
      key: const ValueKey('health-consent-screen'),
      title: healthConsentTitle,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
          child: Text(
            healthConsentIntro,
            style: GainerTypography.body.copyWith(color: colors.primaryText),
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        const _Paragraph(
          header: healthConsentCategoriesHeader,
          text: healthConsentCategories,
        ),
        const _Paragraph(
          header: healthConsentPurposeHeader,
          text: healthConsentPurpose,
        ),
        const _Paragraph(
          header: healthConsentStorageHeader,
          text: healthConsentStorage,
        ),
        const _Paragraph(
          header: healthConsentRevocationHeader,
          text: healthConsentRevocation,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
          child: Text(
            healthConsentAdultsOnly,
            key: const ValueKey('health-consent-adults-only'),
            style: GainerTypography.body.copyWith(
              color: colors.primaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('health-consent-policy-link'),
              title: healthConsentPolicyLabel,
              leadingIcon: CupertinoIcons.doc_text,
              showChevron: true,
              onTap: () =>
                  openPrivacyPolicy(context, widget.consent.openPrivacyPolicy),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        if (offline)
          Padding(
            padding: const EdgeInsets.only(bottom: GainerSpacing.s),
            child: Text(
              healthConsentOnlineRequired,
              key: const ValueKey('health-consent-offline'),
              textAlign: TextAlign.center,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('health-consent-error'),
            occurrence: _attempts,
            padding: const EdgeInsets.only(bottom: GainerSpacing.s),
          ),
        GainerPillButton(
          key: const ValueKey('health-consent-grant'),
          label: _error == null
              ? healthConsentGrantLabel
              : healthConsentRetryLabel,
          expand: true,
          isLoading: _granting,
          onPressed: _busy || offline ? null : _grant,
        ),
        const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          key: const ValueKey('health-consent-decline'),
          label: healthConsentDeclineLabel,
          variant: GainerPillVariant.tonal,
          expand: true,
          isLoading: _declining,
          onPressed: _busy ? null : _decline,
        ),
        const SizedBox(height: GainerSpacing.l),
      ],
    );
  }
}

/// Überschrift und Absatz; die Überschrift ist für VoiceOver eine
/// Überschrift.
class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.header, required this.text});

  final String header;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.xs,
        0,
        GainerSpacing.xs,
        GainerSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              header,
              style: GainerTypography.cardTitle.copyWith(
                color: colors.primaryText,
              ),
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            text,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ],
      ),
    );
  }
}
