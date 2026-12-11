import 'package:flutter/foundation.dart';

import '../../../data/repositories/sharing/share_link_repository.dart';
import '../../../data/repositories/sync/sync_status.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/sharing/share_link.dart';

/// Alles, was Teilen-Sheet und Verwaltung „Geteilte Links“ vom Konto
/// brauchen. Die Shell baut es; ohne Wert bieten Training und Ernährungstag
/// „Als Link teilen“ nicht an.
@immutable
class ShareLinkFeature {
  const ShareLinkFeature({
    required this.repository,
    required this.synchronize,
    required this.syncStatus,
    required this.share,
    required this.externalUrls,
    this.heartRateAvailable,
    this.clock = DateTime.now,
  });

  final ShareLinkRepository repository;

  /// Stößt den Sync an, damit der Server den neuesten Stand hat. Fehler
  /// fängt das Sheet ab; der Hinweis auf offene Änderungen bleibt dann.
  final Future<void> Function() synchronize;

  /// Offene Änderungen und Konflikte fehlen auf dem Server und damit im Link.
  final ValueListenable<SyncStatus> syncStatus;

  /// iOS-Teilen-Sheet für den neuen Link.
  final UrlSharePlatform share;

  /// „Seite ansehen“ im Safari-View-Controller.
  final ExternalUrlPlatform externalUrls;

  /// Ob das Training bzw. ein beendetes Training des Tages eine Pulsreihe
  /// hat; nur dann zeigt das Sheet den Schalter „Puls“. Ohne Wert nie.
  final Future<bool> Function(ShareLinkTarget target)? heartRateAvailable;

  /// Für Datumsangaben wie „Di., 8. Dez.“ und „bis 9. Jan.“.
  final DateTime Function() clock;
}
