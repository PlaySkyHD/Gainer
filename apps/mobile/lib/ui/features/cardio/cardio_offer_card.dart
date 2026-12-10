import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_live_screen.dart';
import 'cardio_session_controller.dart';
import 'cardio_settings_screen.dart';
import 'cardio_start_sheet.dart';

/// „Cardio anhängen“ für die Zusammenfassung eines Krafttrainings: zeigt
/// zuletzt genutzte Vorlage bzw. Zielbereich und den Gurt. „Starten“ beginnt
/// sofort mit diesen Werten, „Anpassen“ öffnet das Start-Sheet.
///
/// Die Karte fehlt, wenn die Einstellung aus ist oder schon eine Cardio-Einheit
/// oder Erholung läuft. Nach einem Start bleibt sie für diese Zusammenfassung
/// verborgen.
class CardioOfferCard extends StatefulWidget {
  const CardioOfferCard({required this.feature, super.key});

  final CardioFeature feature;

  @override
  State<CardioOfferCard> createState() => _CardioOfferCardState();
}

class _CardioOfferCardState extends State<CardioOfferCard> {
  bool _starting = false;
  bool _started = false;
  String? _error;

  CardioPreferences get _preferences => widget.feature.repository.preferences;

  @override
  void initState() {
    super.initState();
    _preferences.read().ignore();
    _preferences.templates.load().ignore();
    // Gurtstatus für die Anzeige; ohne Bluetooth bleibt er „nicht verbunden“.
    widget.feature.session.refreshStatus().ignore();
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      await widget.feature.session.startWithLastValues();
    } on CardioLocationPermissionException catch (error) {
      // Strecke wie zuletzt gewählt, aber ohne Standortfreigabe (#823): Das
      // Start-Sheet erklärt das und bietet „Ohne Strecke starten“ an.
      if (mounted) setState(() => _starting = false);
      if (mounted) await _adjust(locationAuthorization: error.authorization);
      return;
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _starting = false;
          _error = _startError(error);
        });
      }
      return;
    }
    if (!mounted) return;
    // Die Aufzeichnung läuft: spürbar bestätigen.
    unawaited(GainerHaptics.confirm());
    setState(() {
      _starting = false;
      _started = true;
    });
    await openCardioLive(context, widget.feature);
  }

  static String _startError(Object error) => switch (error) {
    CardioTemplateResolutionException(:final message) => message,
    _ => 'Die Einheit konnte nicht gestartet werden.',
  };

  Future<void> _adjust({LocationAuthorization? locationAuthorization}) async {
    final started = await showCardioStartSheet(
      context,
      widget.feature,
      locationAuthorization: locationAuthorization,
    );
    if (started != true || !mounted) return;
    setState(() => _started = true);
    await openCardioLive(context, widget.feature);
  }

  String _strapText(CardioSessionController session) {
    if (session.sensorId == null) {
      return 'Kein Gurt – es wird kein Puls erfasst';
    }
    final status = cardioSensorStatus(
      session.connectionState,
      batteryPercent: session.batteryPercent,
    );
    return '${session.sensorName ?? 'Pulsgurt'} · $status';
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.feature.session;
    return ListenableBuilder(
      listenable: Listenable.merge([
        session,
        _preferences.values,
        _preferences.templates.own,
      ]),
      builder: (context, _) {
        final values = _preferences.values.value;
        if (_started || !values.offerAfterStrength || session.isBusy) {
          return const SizedBox.shrink();
        }
        final colors = GainerDesign.colorsOf(context);
        final template = _preferences.templates.templateById(
          values.lastTemplateId,
        );
        final missingZones =
            template != null && template.needsZones && values.zones.isEmpty;
        // Sportart zuerst, damit klar ist, womit „Starten“ beginnt.
        final target =
            '${values.lastActivityType.label} · '
            '${template?.name ?? 'Zielbereich ${values.lastZone} bpm'}';
        final strap = _strapText(session);
        return Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.m),
          child: GainerCard(
            key: const ValueKey('cardio-offer-card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      cardioActivityIcon(values.lastActivityType),
                      size: 22,
                      color: colors.accent,
                    ),
                    const SizedBox(width: GainerSpacing.xs),
                    Expanded(
                      child: Text(
                        'Cardio anhängen',
                        style: GainerTypography.cardTitle.copyWith(
                          color: colors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: GainerSpacing.xs),
                Text(
                  target,
                  key: const ValueKey('cardio-offer-target'),
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                Text(
                  strap,
                  key: const ValueKey('cardio-offer-strap'),
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                if (missingZones) ...[
                  const SizedBox(height: GainerSpacing.xs),
                  // Erklärung als Text, der Weg dorthin als Verweis mit
                  // Chevron: kein tippbarer Text ohne Form (Spec 3.4).
                  Text(
                    'Diese Vorlage braucht Pulszonen. Trage unter '
                    '„Persönliche Daten“ Geburtsdatum oder maximale '
                    'Herzfrequenz ein.',
                    style: GainerTypography.footnote.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                  GainerTextAction(
                    key: const ValueKey('cardio-offer-missing-zones'),
                    label: 'Persönliche Daten',
                    chevron: true,
                    onPressed: () => openHeartData(
                      context,
                      preferences: _preferences,
                      feature: widget.feature,
                    ),
                  ),
                ],
                if (_error case final error?) ...[
                  const SizedBox(height: GainerSpacing.xs),
                  GainerErrorText(error),
                ],
                const SizedBox(height: GainerSpacing.s),
                // Tonal: Die Hauptaktion der Zusammenfassung ist „Fertig“,
                // höchstens eine Signaltaste je Screen (Spec 1).
                GainerPillButton(
                  key: const ValueKey('cardio-offer-start'),
                  label: 'Starten',
                  icon: CupertinoIcons.play_fill,
                  expand: true,
                  variant: GainerPillVariant.tonal,
                  isLoading: _starting,
                  onPressed: missingZones ? null : _start,
                ),
                const SizedBox(height: GainerSpacing.xxs),
                // Nebenweg als Verweis: öffnet das Start-Sheet.
                GainerTextAction(
                  key: const ValueKey('cardio-offer-adjust'),
                  label: 'Anpassen',
                  chevron: true,
                  onPressed: _starting ? null : _adjust,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
