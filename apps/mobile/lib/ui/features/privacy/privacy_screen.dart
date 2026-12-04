import 'package:flutter/cupertino.dart';

import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';

const aiConsentSwitchLabel = 'Fotos und Texte an OpenAI senden';
const aiConsentFooter =
    'Nötig für die Schätzung aus Text, Diktat oder Foto, den Etiketten-Scan '
    'und den Muskelvorschlag; alles andere geht ohne.';
const aiConsentRevokeFailed =
    'Die Zustimmung konnte nicht widerrufen werden. Versuche es erneut.';
const _onlineRequired = 'Online erforderlich';

/// „Mehr → Datenschutz“: Datenschutzerklärung und KI-Zustimmung.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({
    required this.consent,
    required this.openPrivacyPolicy,
    super.key,
  });

  final AiConsentRepository consent;

  /// Öffnet die Datenschutzerklärung am Edge.
  final Future<void> Function() openPrivacyPolicy;

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _loading = false;
  bool _loadFailed = false;
  bool _busy = false;
  String? _error;

  AiConsentRepository get _consent => widget.consent;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Der Schalter zeigt den Serverstand, nicht einen älteren bekannten.
  Future<void> _load() async {
    if (!_consent.online) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      await _consent.refresh();
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _change(bool enable) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (enable) {
        await showAiConsentDialog(context, _consent);
      } else {
        await _consent.revoke();
      }
    } on Object {
      if (mounted) setState(() => _error = aiConsentRevokeFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Datenschutz',
      children: [
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('privacy-policy-link'),
              title: aiConsentPolicyLabel,
              leadingIcon: CupertinoIcons.doc_text,
              showChevron: true,
              onTap: () => openPrivacyPolicy(context, widget.openPrivacyPolicy),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        ValueListenableBuilder<bool?>(
          valueListenable: _consent.granted,
          builder: (context, granted, _) => GainerGroupedSection(
            header: 'KI-Auswertung',
            footer: aiConsentFooter,
            children: [_consentRow(granted)],
          ),
        ),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('privacy-ai-consent-error'),
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  Widget _consentRow(bool? granted) {
    final unavailable = !_consent.online || _loadFailed;
    return GainerListRow(
      key: const ValueKey('privacy-ai-consent-row'),
      title: aiConsentSwitchLabel,
      leadingIcon: CupertinoIcons.sparkles,
      subtitle: unavailable ? _onlineRequired : null,
      trailing: _consentControl(granted, enabled: !unavailable && !_busy),
    );
  }

  /// Beim Laden ein Aktivitätsindikator statt des Schalters.
  Widget _consentControl(bool? granted, {required bool enabled}) {
    if (_loading) {
      return const CupertinoActivityIndicator(
        key: ValueKey('privacy-ai-consent-loading'),
      );
    }
    return GainerSwitch(
      key: const ValueKey('privacy-ai-consent-switch'),
      value: granted ?? false,
      onChanged: enabled ? _change : null,
    );
  }
}
