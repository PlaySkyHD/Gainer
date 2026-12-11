import 'package:flutter/foundation.dart';

import '../../../domain/models/sharing/share_link.dart';
import '../../models/api/share_link_api_models.dart';
import '../../services/api/api_client.dart';

/// Öffentliche Teilen-Links des Kontos. Nur online und nicht im Sync: Der
/// Server erstellt beim Erstellen eine Momentaufnahme. Fehler kommen als
/// [ShareLinkException] mit [ShareLinkFailure].
abstract interface class ShareLinkRepository {
  /// Ohne Verbindung geht weder Erstellen noch Laden noch Beenden.
  bool get online;

  /// Zahl der aktiven Links, sobald die Liste einmal geladen ist; sonst null.
  ValueListenable<int?> get activeCount;

  Future<CreatedShareLink> create(ShareLinkDraft draft);

  /// Aktive Links, neueste zuerst.
  Future<List<ShareLinkSummary>> list();

  /// Beendet den Link. Ist er schon weg (404), gilt er ebenfalls als beendet.
  Future<void> revoke(String id);
}

class ApiShareLinkRepository implements ShareLinkRepository {
  ApiShareLinkRepository({required this.api, required this.online});

  final ApiClient api;

  @override
  final bool online;

  final ValueNotifier<int?> _activeCount = ValueNotifier(null);

  @override
  ValueListenable<int?> get activeCount => _activeCount;

  /// Adresse eines Links: immer die Server-Adresse der App plus [path], nie
  /// eine Adresse aus einer anderen Quelle.
  Uri linkFor(String path) =>
      Uri.parse('${api.configuration.canonicalApiOrigin}$path');

  @override
  Future<CreatedShareLink> create(ShareLinkDraft draft) async {
    final created = await _call(
      () => api.createShareLink(ApiShareLinkRequest(draft)),
    );
    final count = _activeCount.value;
    if (count != null) _activeCount.value = count + 1;
    return CreatedShareLink(
      id: created.id,
      url: linkFor(created.path),
      title: created.title,
      expiresAt: created.expiresAt,
    );
  }

  @override
  Future<List<ShareLinkSummary>> list() async {
    final result = await _call(api.listShareLinks);
    _activeCount.value = result.items.length;
    return result.items;
  }

  @override
  Future<void> revoke(String id) async {
    try {
      await _call(() => api.deleteShareLink(id));
    } on ShareLinkException catch (error) {
      if (error.failure != ShareLinkFailure.notFound) rethrow;
    }
    final count = _activeCount.value;
    if (count != null && count > 0) _activeCount.value = count - 1;
  }

  Future<T> _call<T>(Future<T> Function() request) async {
    if (!online) throw const ShareLinkException(ShareLinkFailure.offline);
    try {
      return await request();
    } on ApiException catch (error) {
      throw ShareLinkException(failureOf(error));
    } on ShareLinkException {
      rethrow;
    } catch (_) {
      throw const ShareLinkException(ShareLinkFailure.failed);
    }
  }

  /// Ordnet ein Problem des Servers einem [ShareLinkFailure] zu; ein
  /// Netzfehler gilt als offline.
  static ShareLinkFailure failureOf(ApiException error) =>
      switch ((error.statusCode, error.code)) {
        (_, 'network_error') => ShareLinkFailure.offline,
        (_, 'share_link_not_found') => ShareLinkFailure.notFound,
        (_, 'share_link_day_empty') => ShareLinkFailure.emptyDay,
        (_, 'share_link_period_empty') => ShareLinkFailure.emptyPeriod,
        (_, 'share_link_limit_reached') => ShareLinkFailure.limitReached,
        (_, 'share_link_too_large') => ShareLinkFailure.tooLarge,
        (_, 'share_link_invalid') => ShareLinkFailure.invalid,
        (429, _) || (_, 'rate_limited') => ShareLinkFailure.rateLimited,
        _ => ShareLinkFailure.failed,
      };
}
