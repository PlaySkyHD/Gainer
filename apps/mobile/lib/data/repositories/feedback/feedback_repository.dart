import '../../../domain/models/feedback/feedback.dart';
import '../../models/api/feedback_api_models.dart';
import '../../services/api/api_client.dart';
import '../../services/platform/platform_ports.dart';

/// Ergebnis eines Sendeversuchs; nur [sent] leert das Formular.
enum FeedbackSubmitResult { sent, offline, rateLimited, invalid, failed }

/// Feedback an den Betrieb senden (Fehler, Wunsch, Frage). Fehler kommen als
/// Ergebnis zurück, nie als Ausnahme.
abstract interface class FeedbackRepository {
  /// Senden geht nur mit Verbindung.
  bool get online;

  Future<FeedbackSubmitResult> submit({
    required FeedbackCategory category,
    required String text,
    String? area,
  });
}

class ApiFeedbackRepository implements FeedbackRepository {
  ApiFeedbackRepository({
    required this.api,
    required this.online,
    required this.appVersion,
  });

  final ApiClient api;
  final AppVersionPlatform appVersion;

  @override
  final bool online;

  @override
  Future<FeedbackSubmitResult> submit({
    required FeedbackCategory category,
    required String text,
    String? area,
  }) async {
    if (!online) return FeedbackSubmitResult.offline;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return FeedbackSubmitResult.invalid;
    try {
      await api.submitFeedback(
        ApiFeedbackSubmission(
          category: category,
          area: area,
          text: trimmed,
          client: await _version(),
        ),
      );
      return FeedbackSubmitResult.sent;
    } on ApiException catch (error) {
      return switch ((error.statusCode, error.code)) {
        (_, 'network_error') => FeedbackSubmitResult.offline,
        (429, _) ||
        (_, 'feedback_rate_limited') => FeedbackSubmitResult.rateLimited,
        (400, _) || (_, 'feedback_invalid') => FeedbackSubmitResult.invalid,
        _ => FeedbackSubmitResult.failed,
      };
    } catch (_) {
      return FeedbackSubmitResult.failed;
    }
  }

  /// Ohne Version geht das Feedback trotzdem hinaus.
  Future<String?> _version() async {
    try {
      final version = (await appVersion.appVersion()).trim();
      return version.isEmpty ? null : version;
    } catch (_) {
      return null;
    }
  }
}
