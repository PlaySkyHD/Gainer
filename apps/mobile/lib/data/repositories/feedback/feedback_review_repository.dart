import '../../../domain/models/feedback/feedback.dart';
import '../../models/api/feedback_api_models.dart';
import '../../services/auth/mobile_auth_controller.dart';

/// Sichtung von Feedback durch Admins der Kontoverwaltung.
abstract interface class FeedbackReviewRepository {
  Future<ApiFeedbackList> list(FeedbackListFilter filter);

  /// Öffnet ein Feedback; `new` wird dabei `seen`.
  Future<ApiFeedbackDetail> detail(String id);

  /// Setzt `adopted` oder `discarded`.
  Future<void> setStatus(String id, FeedbackStatus status);
}

/// Läuft über die Admin-Aufrufe des Kontos: ohne Rolle oder Verbindung
/// scheitern sie, bei 403 lädt die App die Rolle neu.
class OperatorFeedbackReviewRepository implements FeedbackReviewRepository {
  OperatorFeedbackReviewRepository(this.controller);

  final MobileAuthController controller;

  @override
  Future<ApiFeedbackList> list(FeedbackListFilter filter) =>
      controller.listOperatorFeedback(filter);

  @override
  Future<ApiFeedbackDetail> detail(String id) =>
      controller.getOperatorFeedback(id);

  @override
  Future<void> setStatus(String id, FeedbackStatus status) =>
      controller.setOperatorFeedbackStatus(id, status);
}
