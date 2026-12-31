import 'dart:async';

import 'package:drift/drift.dart' show StringExpressionOperators;
import 'package:flutter/foundation.dart';

import '../../../domain/models/access/invitation_password_policy.dart';
import '../../../domain/models/feedback/feedback.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../../ui/core/view_models/mobile_shell_view_model.dart';
import '../../../ui/features/body/body_view_model.dart';
import '../../../ui/features/body/health/health_review_view_model.dart';
import '../../../ui/features/body/photos/progress_photos_view_model.dart';
import '../../../ui/features/cardio/cardio_session_controller.dart';
import '../../../ui/features/nutrition/energy_calculator_view_model.dart';
import '../../../ui/features/nutrition/nutrition_targets_editor.dart'
    show NutritionHealthAccess;
import '../../../ui/features/nutrition/nutrition_view_model.dart';
import '../../../ui/features/progress/progress_view_model.dart';
import '../../../ui/features/training/active_workout_controller.dart';
import '../../../ui/features/training/rest_timer_controller.dart';
import '../../../ui/features/training/workout_heart_rate_recorder.dart';
import '../../../ui/features/training/workout_watch_energy_recorder.dart';
import '../../models/api/api_models.dart';
import '../../models/api/feedback_api_models.dart';
import '../../models/local/local_mutation.dart';
import '../../repositories/body/body_measurement_repository.dart';
import '../../repositories/body/body_repository.dart';
import '../../repositories/body/progress_photo_store.dart';
import '../../repositories/cardio/cardio_repository.dart';
import '../../repositories/cardio/watch_recording_importer.dart';
import '../../repositories/connectors/assistant_connections.dart';
import '../../repositories/health/cardio_health_exporter.dart';
import '../../repositories/health/check_in_health_coordinator.dart';
import '../../repositories/health/daily_activity_repository.dart';
import '../../repositories/health/daily_recovery_repository.dart';
import '../../repositories/health/health_activity_importer.dart';
import '../../repositories/health/health_authorization.dart';
import '../../repositories/health/health_measurement_imports.dart';
import '../../repositories/health/health_review_coordinator.dart';
import '../../repositories/health/health_waist_sync.dart';
import '../../repositories/health/health_weight_sync.dart';
import '../../repositories/health/health_workout_auto_exporter.dart';
import '../../repositories/health/waist_health_coordinator.dart';
import '../../repositories/insights/insights_repository.dart';
import '../../repositories/insights/observed_expenditure_source.dart';
import '../../repositories/insights/week_review_source.dart';
import '../../repositories/insights/year_review_source.dart';
import '../../repositories/nutrition/api_nutrition_online_provider.dart';
import '../../repositories/nutrition/bls_food_catalog.dart';
import '../../repositories/nutrition/nutrition_repository.dart';
import '../../repositories/onboarding/first_steps.dart';
import '../../repositories/privacy/ai_consent_repository.dart';
import '../../repositories/privacy/health_consent_repository.dart';
import '../../repositories/profile/personal_data.dart';
import '../../repositories/profile/profile_repository.dart';
import '../../repositories/release_notes/release_notes_repository.dart';
import '../../repositories/reminders/reminder_repository.dart';
import '../../repositories/sharing/share_link_repository.dart';
import '../../repositories/sync/local_sync_store.dart';
import '../../repositories/sync/sync_repository.dart';
import '../../repositories/sync/sync_status.dart';
import '../../repositories/timer/rest_timer_store.dart';
import '../../repositories/timer/training_rest_settings_repository.dart';
import '../../repositories/training/api_exercise_catalog_provider.dart';
import '../../repositories/training/mobility_catalog_provider.dart';
import '../../repositories/training/muscle_suggestion_service.dart';
import '../../repositories/training/training_import_repository.dart';
import '../../repositories/training/training_log_repository.dart';
import '../../repositories/training/unit_energy_people.dart';
import '../../repositories/training/workout_heart_rate_drafts.dart';
import '../../repositories/training/workout_watch_metrics_drafts.dart';
import '../../services/api/api_client.dart';
import '../../services/api/api_session_service.dart';
import '../../services/local/local_database.dart';
import '../../services/local/pending_handover_secret_store.dart';
import '../../services/native/extension_snapshot_generation.dart';
import '../../services/native/live_set_command_runner.dart';
import '../../services/native/native_feature_lifecycle_coordinator.dart';
import '../../services/native/reminder_scheduler.dart';
import '../../services/native/today_widget_publisher.dart';
import '../../services/native/training_live_activity_coordinator.dart';
import '../../services/native/watch_session_coordinator.dart';
import '../../services/native/workout_set_commands.dart';
import '../../services/platform/health_activity_platform.dart';
import '../../services/platform/pigeon_app_version_platform.dart';
import '../../services/platform/pigeon_external_url_platform.dart';
import '../../services/platform/pigeon_health_activity_platform.dart';
import '../../services/platform/pigeon_native_features_platform.dart';
import '../../services/platform/pigeon_reminder_platform.dart';
import '../../services/platform/pigeon_watch_platform.dart';
import '../../services/platform/platform_ports.dart';
import '../../services/platform/watch_platform.dart';
import '../../services/platform/watch_recording_platform.dart';
import '../platform/pigeon_passkey_platform.dart';
import '../platform/pigeon_pending_handover_secret_store.dart';
import '../platform/pigeon_pending_removal_platform.dart';
import '../platform/pigeon_secure_session_platform.dart';
import 'sync_foreground_scheduler.dart';

const _routeAccountChangedMessage =
    'The account changed before the native route opened.';
const _operatorAccessRequiredMessage = 'Operator access is required.';
const _operatorOnlineRequiredMessage =
    'Operatoraktionen erfordern eine Online-Sitzung.';
const _sessionExpiredMessage =
    'Deine Anmeldung ist abgelaufen. Melde dich erneut an; deine lokalen Daten bleiben auf dem Gerät.';
const _accountLockedMessage = 'Dieses Konto ist gesperrt.';
const _accountDeletedMessage =
    'Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.';
const _accountDeletedCleanupPendingMessage = 'Dieses Konto wurde gelöscht.';

/// Hinweis auf der Anmeldung nach „Ablehnen“ der Gesundheits-Einwilligung.
const healthConsentDeclinedMessage =
    'Gainer ist ohne Einwilligung nicht nutzbar.';

class MobileAppConfiguration {
  const MobileAppConfiguration({required this.api});
  final Uri api;

  /// Öffentliche Datenschutzerklärung am Edge unter dem kanonischen
  /// API-Ursprung. Nur hier wird diese URL gebaut.
  Uri get privacyPolicyUri =>
      Uri.parse('${ApiConfiguration.canonicalOrigin(api)}/datenschutz');

  static MobileAppConfiguration? fromEnvironment({bool debug = kDebugMode}) {
    const rawApi = String.fromEnvironment('GAINER_API_ORIGIN');
    const loopbackOptIn = bool.fromEnvironment('GAINER_ALLOW_LOOPBACK_HTTP');
    if (rawApi.isEmpty) return null;
    final api = Uri.tryParse(rawApi);
    if (api == null) return null;
    final allowLoopback = debug && loopbackOptIn && _isLoopback(api);
    try {
      ApiConfiguration(
        apiOrigin: api,
        allowInsecureLoopbackForDevelopment: allowLoopback,
      );
    } on ArgumentError {
      return null;
    }
    return MobileAppConfiguration(api: api);
  }

  static bool _isLoopback(Uri value) =>
      const {'localhost', '127.0.0.1', '::1'}.contains(value.host);
}

enum MobileAuthState { starting, signedOut, signedIn, offlineKnownUser }

ApiClient _createDefaultApi(ApiConfiguration configuration) =>
    ApiClient(configuration: configuration);

/// Wohin ein Fehler im Anmeldeformular gehört. Ein Feldfehler bleibt ein
/// Misserfolg: [MobileAuthController.errorMessage] ist auch dann gesetzt.
enum AuthErrorTarget { form, password }

/// Owns the active account scope. A profile becomes available only after the
/// API confirms its identity or after a valid secure checkpoint identifies a
/// previously authenticated local profile. When the server rejects the device
/// session, the profile closes and its local data stays on the device.
class MobileAuthController extends ChangeNotifier
    implements NativeRouteConsumer {
  MobileAuthController({
    required this.configuration,
    ApiClient Function(ApiConfiguration configuration)? apiFactory,
    SecureSessionPlatform? secureSessions,
    PasskeyPlatform? passkeys,
    PendingHandoverSecretStore? handoverSecrets,
    PigeonNativeFeaturesPlatform? nativeFeatures,
    CapturePlatform? capture,
    HealthPlatform? health,
    ExtensionSnapshotPlatform? snapshots,
    HapticsPlatform? haptics,
    DictationPlatform? dictation,
    HealthActivityPlatform? healthActivity,
    HealthWorkoutSyncPlatform? healthWorkoutSync,
    ExternalUrlPlatform? externalUrls,
    AppVersionPlatform? appVersion,
    WatchPlatform? watch,
    Future<LocalDatabase> Function(String accountId)? accountDatabaseFactory,
    Future<LocalDatabase> Function()? installationDatabaseFactory,
    Future<void> Function(String accountId)? accountDatabaseDeleter,
  }) : apiFactory = apiFactory ?? _createDefaultApi,
       secureSessions = secureSessions ?? PigeonSecureSessionPlatform(),
       passkeys = passkeys ?? PigeonPasskeyPlatform(),
       handoverSecrets = handoverSecrets ?? PigeonPendingHandoverSecretStore(),
       nativeFeatures = nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       capture = capture ?? nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       health = health ?? nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       snapshots =
           snapshots ?? nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       haptics = haptics ?? nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       dictation =
           dictation ?? nativeFeatures ?? PigeonNativeFeaturesPlatform(),
       // Apple Health gibt es nur auf iOS; Tests laufen ohne Import.
       healthActivity =
           healthActivity ??
           (defaultTargetPlatform == TargetPlatform.iOS
               ? PigeonHealthActivityPlatform()
               : null),
       // Automatisches Sichern in Apple Health ebenso nur auf iOS.
       healthWorkoutSync =
           healthWorkoutSync ??
           (defaultTargetPlatform == TargetPlatform.iOS
               ? nativeFeatures ?? PigeonNativeFeaturesPlatform()
               : null),
       externalUrls = externalUrls ?? PigeonExternalUrlPlatform(),
       appVersion = appVersion ?? PigeonAppVersionPlatform(),
       // Die Apple Watch gibt es nur mit iOS; Tests laufen ohne Uhr.
       watch =
           watch ??
           (defaultTargetPlatform == TargetPlatform.iOS
               ? PigeonWatchPlatform()
               : null),
       accountDatabaseFactory =
           accountDatabaseFactory ?? LocalDatabase.openForAccount,
       installationDatabaseFactory =
           installationDatabaseFactory ?? LocalDatabase.openInstallationStore,
       accountDatabaseDeleter =
           accountDatabaseDeleter ?? LocalDatabase.deleteForAccount;

  final MobileAppConfiguration configuration;
  final ApiClient Function(ApiConfiguration configuration) apiFactory;
  final SecureSessionPlatform secureSessions;
  final PasskeyPlatform passkeys;
  final PendingHandoverSecretStore handoverSecrets;
  final PigeonNativeFeaturesPlatform nativeFeatures;
  final CapturePlatform capture;
  final HealthPlatform health;
  final ExtensionSnapshotPlatform snapshots;
  final HapticsPlatform haptics;

  /// Mitteilungen der lokalen Erinnerungen (#1152). Kein Parameter, damit der
  /// Konstruktor nicht weiter wächst; Tests setzen einen Ersatz.
  ReminderPlatform reminderPlatform = PigeonReminderPlatform();
  final DictationPlatform dictation;

  /// Löschaufträge im Schlüsselbund; nur auf iOS. Kein Parameter wie
  /// [reminderPlatform].
  PendingRemovalPlatform? pendingRemovalPlatform =
      defaultTargetPlatform == TargetPlatform.iOS
      ? PigeonPendingRemovalPlatform()
      : null;

  /// Fotoordner der Konten (#1216). Kein Parameter wie [reminderPlatform].
  ProgressPhotoFolders photoFolders = ProgressPhotoFolders();

  /// Automatischer Import aus Apple Health; null schaltet ihn ab.
  final HealthActivityPlatform? healthActivity;

  /// Automatisches Sichern von Trainings in Apple Health; null schaltet es ab.
  final HealthWorkoutSyncPlatform? healthWorkoutSync;

  /// Öffnet externe Seiten wie die Datenschutzerklärung.
  final ExternalUrlPlatform externalUrls;

  /// Version der App, die etwa Feedback mitsendet.
  final AppVersionPlatform appVersion;

  /// Gainer-Watch-App und HRV der Apple Watch; null schaltet die Uhr ab.
  final WatchPlatform? watch;
  final Future<LocalDatabase> Function(String accountId) accountDatabaseFactory;
  final Future<LocalDatabase> Function() installationDatabaseFactory;

  /// Entfernt die lokale Datenbank eines gelöschten Kontos; die Datenbanken
  /// anderer Konten auf dem Gerät bleiben.
  final Future<void> Function(String accountId) accountDatabaseDeleter;
  final MobileShellViewModel shell = MobileShellViewModel();
  MobileAuthState state = MobileAuthState.starting;
  AccountScope? account;
  String? errorMessage;

  /// Ort von [errorMessage]; nur bei einem Fehler aussagekräftig.
  AuthErrorTarget errorTarget = AuthErrorTarget.form;
  String? statusMessage;
  ApiClient? _api;
  LocalDatabase? _installationDatabase;
  bool _disposed = false;

  /// True, wenn [initialize] ein gespeichertes Konto geöffnet hat (online oder
  /// offline), die App also schon eingerichtet war. Jede spätere Anmeldung
  /// setzt es zurück. Entscheidet, ob „Was ist neu“ ohne gespeicherte Version
  /// erscheint (Update) oder still gespeichert wird (Neuinstallation).
  bool get restoredAccountAtStartup => _restoredAccountAtStartup;
  bool _restoredAccountAtStartup = false;

  /// Merker für ein gesperrtes Konto in der Installationsdatenbank.
  _LockedAccountMarker get _lockedAccounts =>
      _LockedAccountMarker(_installationDatabase);

  /// Gelöschte Konten, deren Daten noch auf dem Gerät liegen können.
  _PendingAccountRemovals get _pendingRemovals =>
      _PendingAccountRemovals(_installationDatabase, pendingRemovalPlatform);

  /// Gelöschte Konten, deren Auftrag sich nirgends speichern ließ.
  final Set<String> _unrecordedRemovals = {};

  /// Installationsweiter Merker der gesehenen Release Notes; null, solange
  /// die Installationsdatenbank nicht offen ist.
  ReleaseNotesSeenStore? get releaseNotesSeen {
    final database = _installationDatabase;
    return database == null
        ? null
        : InstallationReleaseNotesSeenStore(database);
  }

  int _sessionGeneration = 0;

  @override
  Future<bool> hasActiveAccountSession() async =>
      account != null &&
      (state == MobileAuthState.signedIn ||
          state == MobileAuthState.offlineKnownUser);

  Future<void> initialize() async {
    await _restoreAtStartup();
    if (account != null || _disposed) return;
    unawaited(_clearExtensionSnapshots());
    unawaited(ReminderScheduler.clearWithoutAccount(reminderPlatform));
  }

  /// Endete die Sitzung, während die App nicht lief (gesperrt, widerrufen,
  /// Absturz beim Abmelden), gibt es keinen Konto-Scope, der die Stände der
  /// Widgets entfernt. Meldet sich gleich danach jemand an, ist dessen
  /// Generation höher, und das Löschen wird abgewiesen.
  Future<void> _clearExtensionSnapshots() async {
    final database = _installationDatabase;
    if (database == null) return;
    try {
      await snapshots.clearWithoutSession(
        minimumGeneration: await ExtensionSnapshotGeneration(database).next(),
      );
    } catch (_) {
      // Widgets sind optional; der nächste Start versucht es erneut.
    }
  }

  Future<void> _restoreAtStartup() async {
    try {
      _installationDatabase = await installationDatabaseFactory();
      final api = _newApi();
      _api = api;
      await _retryPendingRemovals(api);
      final sessions = ApiSessionService(
        api: api,
        secureStorage: secureSessions,
      );
      try {
        final session = await sessions.restore();
        if (session != null) {
          await _openAccount(session, online: true, restored: true);
          if (!_disposed) notifyListeners();
          return;
        }
      } on AccountSessionRejectedException catch (rejection) {
        // Gesperrt oder gelöscht: kein Konto öffnen, auch nicht offline.
        await _signOutAfterStartupRejection(api, rejection);
        return;
      } on Exception catch (error) {
        // Only a real server rejection signs out. Outages (5xx), rate limits
        // (429), blocked redirects and non-JSON bodies (captive portal) keep
        // the stored session and open the offline profile.
        if (!_isTransientRestoreFailure(error)) rethrow;
        if (!await _restoreOffline(sessions, api)) rethrow;
        return;
      }
      // Der Checkpoint ist jetzt verworfen, etwa weil der Server das gelöschte
      // Konto nicht mehr kennt: Auch dessen Auftrag läuft noch in diesem Start.
      await _retryPendingRemovals(api);
      api.close();
      _api = null;
      state = MobileAuthState.signedOut;
    } catch (_) {
      state = MobileAuthState.signedOut;
      errorMessage = 'Die gespeicherte Sitzung konnte nicht wiederhergestellt werden. Melde dich erneut an.';
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _signOutAfterStartupRejection(
    ApiClient api,
    AccountSessionRejectedException rejection,
  ) async {
    api.close();
    _api = null;
    await _handleSessionRejection(
      rejection.reason,
      accountId: rejection.accountId,
      apiOrigin: api.configuration.canonicalApiOrigin,
    );
    if (!_disposed) notifyListeners();
  }

  /// Öffnet das Konto des Checkpoints ohne Verbindung. Liefert false ohne
  /// brauchbaren Checkpoint. Ein gesperrtes oder zum Löschen vorgemerktes
  /// Konto öffnet auch offline nicht; der nächste Start mit Verbindung fragt
  /// den Server erneut.
  Future<bool> _restoreOffline(
    ApiSessionService sessions,
    ApiClient api,
  ) async {
    final checkpoint = await sessions.restoreOffline();
    if (checkpoint == null) return false;
    final closedMessage = await _offlineClosedMessage(checkpoint.userId);
    if (closedMessage != null) {
      api.close();
      _api = null;
      _showSignedOut(closedMessage);
    } else {
      await _openAccount(
        ApiSession(
          userId: checkpoint.userId,
          email: checkpoint.email,
          isAccountOperator: false,
        ),
        online: false,
        restored: true,
      );
    }
    if (!_disposed) notifyListeners();
    return true;
  }

  /// Grund, aus dem das Konto ohne Verbindung geschlossen bleibt, sonst null.
  /// Wirft, wenn sich das nicht feststellen lässt; dann öffnet es ebenso nicht.
  Future<String?> _offlineClosedMessage(String accountId) async {
    if (await _pendingRemovals.contains(accountId)) {
      return _accountDeletedCleanupPendingMessage;
    }
    return await _lockedAccounts.isLocked(accountId)
        ? _accountLockedMessage
        : null;
  }

  static bool _isTransientRestoreFailure(Exception error) {
    if (error is ApiException) {
      final status = error.statusCode;
      return status == null || status == 408 || status == 429 || status >= 500;
    }
    return error is FormatException;
  }

  Future<void> login(String email, String password) async {
    errorMessage = null;
    errorTarget = AuthErrorTarget.form;
    statusMessage = null;
    await _closeCurrentAccount();
    final api = _newApi();
    _api = api;
    try {
      await _recordRemovals();
      final sessions = ApiSessionService(
        api: api,
        secureStorage: secureSessions,
      );
      final session = await sessions.login(email.trim(), password);
      await _openAccount(session, online: true);
    } on ApiException catch (error) {
      api.close();
      _api = null;
      errorMessage = error.statusCode == 401
          ? 'E-Mail-Adresse oder Passwort stimmen nicht.'
          : 'Anmeldung derzeit nicht möglich. Prüfe die Verbindung und versuche es erneut.';
    } catch (_) {
      api.close();
      _api = null;
      errorMessage =
          'Anmeldung fehlgeschlagen. Deine lokalen Profile bleiben erhalten.';
    }
    if (!_disposed) notifyListeners();
  }

  /// Signs in with a passkey. Cancelling the system sheet changes nothing.
  Future<void> loginWithPasskey() async {
    errorMessage = null;
    errorTarget = AuthErrorTarget.form;
    statusMessage = null;
    final api = _newApi();
    try {
      await _recordRemovals();
      final session = await ApiSessionService(
        api: api,
        secureStorage: secureSessions,
      ).loginWithPasskey(passkeys);
      if (session == null) {
        api.close();
        if (!_disposed) notifyListeners();
        return;
      }
      await _closeCurrentAccount();
      _api = api;
      await _openAccount(session, online: true);
    } on ApiException catch (error) {
      api.close();
      errorMessage = error.statusCode == 401
          ? 'Dieser Passkey gehört zu keinem aktiven Konto. Melde dich mit Passwort an.'
          : 'Anmeldung derzeit nicht möglich. Prüfe die Verbindung und versuche es erneut.';
    } catch (_) {
      api.close();
      errorMessage = 'Anmeldung mit Passkey fehlgeschlagen. Deine lokalen Profile bleiben erhalten.';
    }
    if (!_disposed) notifyListeners();
  }

  Future<List<ApiPasskey>> listPasskeys() => _onlineScope().api.listPasskeys();

  /// Creates a passkey for the signed-in account; null when cancelled. Some
  /// minutes after sign-in the server wants the [password] again and answers
  /// 403 `reauthentication_required` without it.
  Future<ApiPasskey?> addPasskey({String? password}) {
    final scope = _onlineScope();
    return ApiSessionService(
      api: scope.api,
      secureStorage: secureSessions,
    ).registerPasskey(
      passkeys,
      name: ApiSessionService.defaultDeviceName,
      password: password,
    );
  }

  Future<void> removePasskey(String id) => _onlineScope().api.deletePasskey(id);

  Future<List<ApiConnectorSession>> listConnectors() =>
      _onlineScope().assistants.list();

  Future<void> removeConnector(String id) =>
      _onlineScope().assistants.remove(id);

  AccountScope _onlineScope() {
    final scope = account;
    if (scope == null) throw StateError('An active account is required.');
    if (!scope.online) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'Das geht nur mit Verbindung.',
      );
    }
    return scope;
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    errorTarget = AuthErrorTarget.form;
    if (!_disposed) notifyListeners();
  }

  /// Entfernt nur einen Fehler am Passwortfeld, etwa sobald die Person das
  /// Passwort bearbeitet. Formularfehler bleiben stehen.
  void clearPasswordError() {
    if (errorTarget != AuthErrorTarget.password) return;
    clearError();
  }

  /// Token eines geöffneten Einladungslinks, bis die Anmeldung es
  /// übernimmt oder der Nutzer es verwirft. Die App nimmt nie ohne Passwort
  /// an und wechselt nie still das Konto.
  String? get pendingInvitationToken => _pendingInvitationToken;
  String? _pendingInvitationToken;

  /// Merkt sich das Token eines Einladungslinks (Universal Link).
  void receiveInvitation(String token) {
    _pendingInvitationToken = token;
    if (!_disposed) notifyListeners();
  }

  /// Übergibt das ausstehende Token genau einmal an die Anmeldung.
  String? takePendingInvitation() {
    final token = _pendingInvitationToken;
    _pendingInvitationToken = null;
    return token;
  }

  /// Verwirft den Link, wenn der angemeldete Nutzer nicht abmelden möchte.
  void discardPendingInvitation() {
    if (_pendingInvitationToken == null) return;
    _pendingInvitationToken = null;
    if (!_disposed) notifyListeners();
  }

  /// Nimmt die Einladung an und öffnet direkt das neue Konto. Ein älterer
  /// Server stellt keine Session aus; dann bittet die App um die Anmeldung.
  Future<void> acceptInvitation(String token, String password) async {
    errorMessage = null;
    errorTarget = AuthErrorTarget.form;
    statusMessage = null;
    await _closeCurrentAccount();
    final api = _newApi();
    _api = api;
    // Ab hier ist das Token verbraucht: Ein Fehler danach darf nicht zu einem
    // erneuten Versuch mit dem Link raten.
    var accepted = false;
    try {
      await _recordRemovals();
      final session = await ApiSessionService(
        api: api,
        secureStorage: secureSessions,
      ).acceptInvitation(token, password);
      accepted = true;
      if (session == null) {
        _closeAcceptApi(api);
        statusMessage = _invitationAcceptedMessage;
      } else {
        await _openAccount(session, online: true);
      }
    } on InvitationAcceptedWithoutSessionException {
      _closeAcceptApi(api);
      statusMessage = _invitationAcceptedMessage;
    } catch (error) {
      _closeAcceptApi(api);
      if (accepted) {
        statusMessage = _invitationAcceptedMessage;
      } else {
        _setInvitationError(error);
      }
    }
    if (!_disposed) notifyListeners();
  }

  static const _invitationAcceptedMessage =
      'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.';

  /// Ordnet einen Fehler vor bestätigter Annahme nach Status und stabilem
  /// Code zu. Servertexte erscheinen nie. Nach einem Verbindungs- oder
  /// Serverfehler kann die Annahme trotzdem gelungen sein; die Texte sagen
  /// deshalb nichts über das Token und nennen die Anmeldung als Ausweg.
  void _setInvitationError(Object error) {
    final (target, message) = switch (error) {
      ApiException(statusCode: 429) => (
        AuthErrorTarget.form,
        'Zu viele Versuche. Bitte warte etwas und versuche es erneut.',
      ),
      ApiException(code: 'network_error') => (
        AuthErrorTarget.form,
        'Die Verbindung zum Server ist fehlgeschlagen. Prüfe deine Internetverbindung und versuche es erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.',
      ),
      ApiException(statusCode: 400, code: 'password_invalid') => (
        AuthErrorTarget.password,
        'Das Passwort erfüllt die Anforderungen nicht. $invitationPasswordRules',
      ),
      ApiException(statusCode: 400, code: 'invalid_invitation') => (
        AuthErrorTarget.form,
        'Diese Einladung ist ungültig, abgelaufen oder wurde bereits benutzt. Bitte die einladende Person um eine neue Einladung. Falls dein Konto bereits aktiviert ist, melde dich an.',
      ),
      _ => (
        AuthErrorTarget.form,
        'Die Einladung konnte derzeit nicht bestätigt werden. Versuche es später erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.',
      ),
    };
    errorTarget = target;
    errorMessage = message;
  }

  void _closeAcceptApi(ApiClient api) {
    api.close();
    if (identical(_api, api)) _api = null;
  }

  /// Lädt die Session neu und übernimmt die Admin-Rolle, ohne das Konto neu
  /// zu öffnen. Ohne Verbindung oder bei einem Fehler bleibt die Rolle, wie
  /// sie ist; der nächste Anlass versucht es erneut.
  Future<void> refreshAccountRole() async {
    final scope = account;
    if (scope == null || !scope.online) return;
    try {
      final session = await scope.api.getSession();
      if (session == null ||
          _disposed ||
          !identical(account, scope) ||
          session.userId != scope.session.userId) {
        return;
      }
      scope.accountOperator.value = session.isAccountOperator;
    } catch (_) {
      // Rolle bleibt bis zum nächsten Vordergrund oder Admin-Aufruf.
    }
  }

  /// Lädt die Zahl der Konten, die auf ihre Löschung warten. Nur Admins der
  /// Kontoverwaltung fragen; für alle anderen bleibt der Wert 0. Ohne
  /// Verbindung oder bei einem Fehler bleibt der bisherige Wert.
  Future<void> refreshDeletionRequests() async {
    final scope = account;
    if (scope == null || !scope.isSessionActive()) return;
    if (!scope.accountOperator.value) {
      scope.pendingDeletionRequests.value = 0;
      return;
    }
    if (!scope.online) return;
    try {
      final count = await scope.api.countDeletionRequests();
      if (_disposed || !identical(account, scope)) return;
      scope.pendingDeletionRequests.value = count;
    } on ApiException catch (error) {
      if (_disposed || !identical(account, scope)) return;
      // 403: Die Rolle ist entzogen; die Kontoverwaltung verschwindet ohnehin.
      if (error.statusCode == 403) scope.pendingDeletionRequests.value = 0;
    } catch (_) {
      // Der nächste Vordergrund versucht es erneut.
    }
  }

  Future<List<ApiAccountSummary>> listOperatorAccounts() =>
      _asOperator((api) => api.listAccounts());

  Future<ApiInvitation> createOperatorInvitation(String email) =>
      _asOperator((api) => api.createInvitation(email.trim()));

  Future<void> setOperatorAccountStatus(String accountId, bool isActive) =>
      _asOperator((api) => api.setAccountStatus(accountId, isActive));

  /// Löscht ein deaktiviertes fremdes Konto endgültig.
  Future<void> deleteOperatorAccount(String accountId) =>
      _asOperator((api) => api.deleteAccount(accountId));

  /// Feedback aller Konten im Filter samt Zahl neuer Einträge.
  Future<ApiFeedbackList> listOperatorFeedback(FeedbackListFilter filter) =>
      _asOperator((api) => api.listFeedback(filter.wire));

  /// Öffnet ein Feedback; der Server setzt `new` dabei auf `seen`.
  Future<ApiFeedbackDetail> getOperatorFeedback(String id) =>
      _asOperator((api) => api.getFeedback(id));

  /// Übernimmt oder verwirft ein neues oder angeschautes Feedback.
  Future<void> setOperatorFeedbackStatus(String id, FeedbackStatus status) =>
      _asOperator((api) => api.setFeedbackStatus(id, status.wire));

  /// Vergibt oder entzieht die Admin-Rolle. Betrifft es das eigene Konto,
  /// lädt die App die Rolle danach neu.
  Future<void> setOperatorAccountRole(
    String accountId,
    bool isAccountOperator,
  ) async {
    await _asOperator(
      (api) => api.setAccountRole(accountId, isAccountOperator),
    );
    if (accountId.toLowerCase() == account?.session.userId.toLowerCase()) {
      await refreshAccountRole();
    }
  }

  /// Führt eine Admin-Aktion aus. Antwortet der Server mit 403, ist die
  /// Rolle entzogen: Die App lädt sie neu, damit die Kontoverwaltung
  /// verschwindet.
  Future<T> _asOperator<T>(Future<T> Function(ApiClient api) action) async {
    final scope = account;
    if (scope == null || !scope.accountOperator.value) {
      throw StateError(_operatorAccessRequiredMessage);
    }
    if (!scope.online) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: _operatorOnlineRequiredMessage,
      );
    }
    try {
      return await action(scope.api);
    } on ApiException catch (error) {
      if (error.statusCode == 403) await refreshAccountRole();
      rethrow;
    }
  }

  /// „Ablehnen“ der Gesundheits-Einwilligung: meldet über den normalen
  /// Abmeldeweg ab (lokale Einträge bleiben) und erklärt auf der Anmeldung,
  /// dass Gainer ohne Einwilligung nicht nutzbar ist.
  Future<void> declineHealthConsent() async {
    await logout();
    statusMessage = null;
    errorTarget = AuthErrorTarget.form;
    errorMessage = healthConsentDeclinedMessage;
    if (!_disposed) notifyListeners();
  }

  /// Widerruft die Gesundheits-Einwilligung. Der Server sperrt das Konto
  /// sofort und widerruft alle Sitzungen; die App schließt es danach wie bei
  /// `account_deactivated`: Der Checkpoint bleibt, damit jeder Start den
  /// Refresh erneut versucht und eine spätere Löschung (`account_deleted`)
  /// die lokale Kopie entfernt. Offline oder bei einer Ablehnung (etwa 409
  /// `last_account_operator`) wirft die Methode und das Konto bleibt offen.
  Future<void> revokeHealthConsent() =>
      _lockOwnAccount((api) => api.revokeHealthConsent());

  /// Fordert die Löschung des eigenen Kontos an. Der Server sperrt es sofort;
  /// die App schließt es danach wie nach dem Widerruf der Einwilligung.
  Future<void> requestAccountDeletion() =>
      _lockOwnAccount((api) => api.requestAccountDeletion());

  /// Führt eine Aktion aus, nach der der Server das eigene Konto gesperrt
  /// hat, und schließt es dann wie bei `account_deactivated`.
  Future<void> _lockOwnAccount(
    Future<void> Function(ApiClient api) action,
  ) async {
    final scope = _onlineScope();
    await action(scope.api);
    await _onSessionRejected(
      scope.generation,
      SessionRejection.accountDeactivated,
    );
  }

  /// Signs every device of the account out, this one included. Throws while
  /// offline or when the server refuses, and then keeps this device signed in.
  Future<void> logoutEverywhere() async {
    await _onlineScope().api.logoutAll();
    await logout();
  }

  Future<void> logout() async {
    final api = _api;
    await _closeCurrentAccount(closeApi: false);
    if (api != null) {
      try {
        await ApiSessionService(
          api: api,
          secureStorage: secureSessions,
        ).logout();
      } catch (_) {
        // Local session and account scope are cleared in the service finally path.
      } finally {
        api.close();
      }
    }
    _api = null;
    state = MobileAuthState.signedOut;
    errorMessage = null;
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> onRouteRequested(NativeAppRouteRequest request) async {
    final routeScope = account;
    final generation = _sessionGeneration;
    if (routeScope == null || !await hasActiveAccountSession()) {
      throw StateError('An active account is required for native routes.');
    }
    if (_disposed ||
        !identical(account, routeScope) ||
        generation != _sessionGeneration ||
        !routeScope.isSessionActive()) {
      throw StateError(_routeAccountChangedMessage);
    }
    final index = switch (request.destination) {
      NativeAppRoute.training => MobileArea.training.index,
      NativeAppRoute.checkIn => MobileArea.body.index,
      NativeAppRoute.nutrition => MobileArea.nutrition.index,
      NativeAppRoute.overview ||
      NativeAppRoute.yearReview => MobileArea.calendar.index,
    };
    _assertRouteAccountUnchanged(routeScope, generation);
    // Widget, Kurzbefehl und Erinnerung zeigen den Tab selbst; ein offenes
    // Vollbild darüber würde ihn verdecken. „Check-in öffnen“ öffnet dort das
    // Formular von heute, wenn heute noch keins gesichert ist; gespeichert
    // wird erst mit „Sichern“. Die Live Activity holt dagegen das laufende
    // Training bzw. die Cardio-Einheit nach vorn.
    if (request.source != NativeRouteSource.liveActivity) {
      shell.requestCloseOverlays();
    }
    shell.selectTab(index);
    if (index == MobileArea.calendar.index) {
      shell.openCalendarDay(LocalDay.of(DateTime.now()));
    }
    if (request.destination == NativeAppRoute.yearReview) {
      shell.requestOpenYearReview();
    }
    // Ohne await seit der Kontoprüfung: Die Anfrage erreicht nur dieses Konto.
    if (request.destination == NativeAppRoute.checkIn &&
        request.source != NativeRouteSource.liveActivity) {
      routeScope.bodyViewModel.requestTodayCheckIn();
    }
    // Die Live Activity öffnet die laufende Cardio-Einheit, sonst das aktive
    // Training; ohne beides bleibt es beim Tab.
    if (request.source == NativeRouteSource.liveActivity &&
        request.destination == NativeAppRoute.training) {
      // Beim Kaltstart liest `load()` den Cardio-Entwurf noch; erst danach
      // stimmt `isRunning`.
      await routeScope.cardioSession.restored;
      _assertRouteAccountUnchanged(routeScope, generation);
      final active = routeScope.activeWorkout.active;
      if (routeScope.cardioSession.isRunning) {
        shell.requestOpenCardio();
      } else if (active != null) {
        shell.requestOpenWorkout(active.workoutId);
      }
    }
  }

  void _assertRouteAccountUnchanged(AccountScope routeScope, int generation) {
    if (_disposed ||
        !identical(account, routeScope) ||
        generation != _sessionGeneration) {
      throw StateError(_routeAccountChangedMessage);
    }
  }

  /// Die Uhr spiegelt erst, wenn Cardio-Entwurf und Training gelesen sind.
  void _activateWatchWhenLoaded(
    AccountScope scope,
    int generation,
    Future<void> workoutLoaded,
  ) {
    final watchSession = scope.watchSession;
    if (watchSession == null) return;
    unawaited(
      Future.wait([scope.cardioSession.restored, workoutLoaded])
          .whenComplete(() {
            if (identical(account, scope) && _sessionGeneration == generation) {
              watchSession.activate();
            }
          }),
    );
  }

  /// Spiegelt Cardio, Training und Ruhemessung auf der Apple Watch; null ohne
  /// Watch-Unterstützung.
  WatchSessionCoordinator? _watchSession({
    required CardioRepository cardio,
    required CardioSessionController cardioSession,
    required ActiveWorkoutController activeWorkout,
    required TrainingLogRepository training,
    required HealthAuthorization authorization,
    required bool Function() isActive,
  }) {
    final platform = watch;
    if (platform == null) return null;
    return WatchSessionCoordinator(
      platform: platform,
      cardio: cardioSession,
      activeWorkout: activeWorkout,
      training: training,
      heartRate: nativeFeatures,
      authorization: authorization,
      readZones: () async => (await cardio.preferences.read()).zones,
      isSessionActive: isActive,
      open: (
        cardio: shell.requestOpenCardio,
        workout: shell.requestOpenWorkout,
      ),
    );
  }

  /// Abgleich von Gewicht und Taille mit Apple Health. Übernahme und Formular
  /// der Körpermaße teilen ein Repository und damit eine Warteschlange.
  HealthMeasurementImports _measurementImports({
    required BodyRepository body,
    required HealthAuthorization authorization,
    required LocalDatabase installation,
    required bool Function() isActive,
  }) {
    final measurements = BodyMeasurementRepository(
      store: body.store,
      ids: body.ids,
      clock: body.clock,
    );
    return HealthMeasurementImports(
      weight: HealthWeightSync(
        platform: health,
        body: body,
        authorization: authorization,
        setting: InstallationHealthWeightAutoImportSetting(installation),
        isActive: isActive,
      ),
      waist: HealthWaistSync(
        platform: health,
        measurements: measurements,
        authorization: authorization,
        setting: InstallationHealthWaistAutoImportSetting(installation),
        isActive: isActive,
      ),
      waistHealth: WaistHealthCoordinator(
        platform: health,
        accountId: body.store.accountId,
        authorization: authorization,
        measurements: measurements,
        deleteSetting: InstallationHealthWaistDeleteSetting(installation),
      ),
    );
  }

  /// Automatischer Import aus Apple Health; null ohne Apple Health.
  HealthActivityImporter? _healthImporter({
    required LocalSyncStore store,
    required CardioRepository cardio,
    required HealthAuthorization authorization,
    required bool Function() isActive,
  }) {
    final platform = healthActivity;
    if (platform == null) return null;
    return HealthActivityImporter(
      platform: platform,
      store: store,
      days: (
        activity: DailyActivityRepository(
          store: store,
          ids: newUuidV4,
          clock: DateTime.now,
        ),
        recovery: DailyRecoveryRepository(
          store: store,
          ids: newUuidV4,
          clock: DateTime.now,
        ),
      ),
      cardio: cardio,
      authorization: authorization,
      isActive: isActive,
    );
  }

  /// Automatisches Sichern von Trainings in Apple Health; null ohne Apple
  /// Health. Die Auslöser nach dem Beenden hängen an Training und Cardio.
  HealthWorkoutAutoExporter? _healthWorkoutExporter({
    required LocalSyncStore store,
    required HealthReviewCoordinator workouts,
    required CardioHealthExporter cardioHealth,
    required CardioRepository cardio,
    required LocalDatabase installDb,
    required bool Function() isActive,
  }) {
    final platform = healthWorkoutSync;
    if (platform == null) return null;
    return HealthWorkoutAutoExporter(
      platform: platform,
      store: store,
      workouts: workouts,
      cardio: cardioHealth,
      setting: InstallationHealthWorkoutAutoExportSetting(installDb),
      cardioChanges: cardio.changes,
      isActive: isActive,
    );
  }

  /// Beobachteter Gesamtumsatz vom Server; offline keiner.
  static ObservedExpenditureSource? _observedExpenditure(
    ApiClient api, {
    required bool online,
  }) => online
      ? ObservedExpenditureSource(
          load: InsightsRepository(api).loadEnergyExpenditure,
          clock: DateTime.now,
        )
      : null;

  /// API und Installationsdatenbank für ein zu öffnendes Konto. Online hat
  /// der Server das Konto bestätigt; eine frühere Sperre ist dann vorbei.
  Future<(ApiClient, LocalDatabase)> _readyStorage({
    required bool online,
  }) async {
    final api = _api;
    final installDb = _installationDatabase;
    if (api == null || installDb == null) {
      throw StateError('App storage is not ready.');
    }
    if (online) await _lockedAccounts.clear();
    return (api, installDb);
  }

  /// Einwilligung in die Verarbeitung von Gesundheitsdaten für das zu
  /// öffnende Konto; nur im Speicher, mit dem Scope verworfen. Jede Antwort
  /// `health_consent_required` dieser Sitzung setzt den Stand auf fehlend.
  HealthConsentRepository _healthConsentFor(
    ApiClient api, {
    required bool online,
    required int generation,
    required void Function() onGranted,
  }) {
    final consent = HealthConsentRepository(
      service: ApiHealthConsentService(api),
      online: online,
      openPrivacyPolicy: () =>
          externalUrls.openExternalUrl(configuration.privacyPolicyUri),
      onGranted: onGranted,
    );
    api.onHealthConsentRequired = () {
      if (generation == _sessionGeneration) consent.markRequired();
    };
    return consent;
  }

  /// Nach der Einwilligung gehen wartende Änderungen hinaus, solange das
  /// Konto noch dasselbe ist.
  void _syncAfterConsent(int generation, AccountScope scope) {
    if (identical(account, scope) && _sessionGeneration == generation) {
      unawaited(scope.syncScheduler.onForeground());
    }
  }

  /// Fehlt die Einwilligung, zeigt die App den Einwilligungsbildschirm.
  /// Offline oder ohne Antwort bleibt der Stand unbekannt und blockiert
  /// nichts.
  static void _loadHealthConsent(
    HealthConsentRepository consent, {
    required bool online,
  }) {
    if (!online) return;
    unawaited(consent.refresh().then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> _openAccount(
    ApiSession session, {
    required bool online,
    bool restored = false,
  }) async {
    _restoredAccountAtStartup = restored;
    final (api, installDb) = await _readyStorage(online: online);
    // Der Server kennt das Konto: Seine Daten bleiben.
    if (online) await _pendingRemovals.remove(session.userId);
    final db = await accountDatabaseFactory(session.userId);
    final store = LocalSyncStore(database: db, accountId: session.userId);
    await store.ensureAccountBound();
    final generation = ++_sessionGeneration;
    api.onSessionRejected = (reason) =>
        unawaited(_onSessionRejected(generation, reason));
    late final AccountScope nextScope;
    // Gilt nur, solange dieser Scope das aktive Konto derselben Sitzung ist.
    bool scopeActive() =>
        identical(account, nextScope) && _sessionGeneration == generation;
    final healthConsent = _healthConsentFor(
      api,
      online: online,
      generation: generation,
      onGranted: () => _syncAfterConsent(generation, nextScope),
    );
    final identity = InstallationIdentityStore(installDb);
    final sync = SyncRepository(
      store: store,
      api: api,
      installationIdentity: identity,
      displayName: ApiSessionService.defaultDeviceName,
      handoverSecrets: handoverSecrets,
    );
    final body = BodyRepository(store: store);
    final personalData = PersonalData(
      store: store,
      profiles: ProfileRepository(
        store: store,
        ids: newUuidV4,
        clock: DateTime.now,
      ),
    );
    // KI-Zustimmung des Kontos; nur im Speicher, mit dem Scope verworfen.
    final aiConsent = AiConsentRepository(
      service: ApiAiConsentService(api),
      online: online,
      openPrivacyPolicy: () =>
          externalUrls.openExternalUrl(configuration.privacyPolicyUri),
    );
    // Körperwerte für die Energie je Einheit (#820).
    final energyPeople = UnitEnergyPeople(
      personalData: personalData,
      body: body,
    );
    final cardio = CardioRepository(
      store: store,
      personalData: personalData,
      energyPeople: energyPeople,
      trackRemote: ApiCardioTrackRemote(api, accountId: session.userId),
    );
    final training = TrainingLogRepository(
      store: store,
      catalog: ApiExerciseCatalogProvider(api, store: store),
      mobilityCatalog: ApiMobilityCatalogProvider(api, store: store),
      muscleSuggestions: ApiMuscleSuggestionService(api),
      aiConsent: aiConsent,
      personalData: personalData,
      cardio: cardio,
      energyPeople: energyPeople,
    );
    final restTimerStore = RestTimerStore(store: store);
    // Pausenvorgaben des Kontos; Timer und Timer-Sheet lesen sie hierüber.
    final restSettings = TrainingRestSettingsRepository(
      store: store,
      ids: newUuidV4,
      clock: DateTime.now,
    );
    final cardioSession = CardioSessionController(
      repository: cardio,
      platform: nativeFeatures,
      notifications: nativeFeatures,
      trainingPreferences: training.preferences,
      watchPlatform: watch,
    )..openSettings = nativeFeatures.openSettings;
    // Strecke für Cardio draußen (#823).
    cardioSession.gpsPlatform = nativeFeatures.gpsTrack;
    final activeWorkout = ActiveWorkoutController(
      training,
      restSettings: restSettings,
      restTimerFactory: (workoutId) => RestTimerController(
        workoutId: workoutId,
        store: restTimerStore,
        notifications: nativeFeatures,
        haptics: haptics,
        alerts: nativeFeatures,
        preferences: training.preferences,
        restSettings: restSettings,
      ),
      // Puls im Krafttraining (#804); startet keine eigene Überwachung,
      // solange Cardio den Monitor hält oder gleich übernimmt.
      heartRateRecorders: WorkoutHeartRateRecorderFactory(
        platform: nativeFeatures,
        drafts: WorkoutHeartRateDrafts(store),
        preferences: cardio.preferences,
        monitorBusy: () => cardioSession.isBusy,
      ),
      // Energie der Apple Watch im Krafttraining (#831), unabhängig vom
      // Pulsschalter.
      watchEnergyRecorders: WorkoutWatchEnergyRecorderFactory(
        platform: nativeFeatures,
        drafts: WorkoutWatchMetricsDrafts(store),
      ),
    );
    // „Satz erledigt“ von Uhr und Live-Aktivität teilt Regeln und Reihenfolge.
    final setCommands = WorkoutSetCommands(
      training: training,
      activeWorkout: activeWorkout,
    );
    // Eine gemeinsame Health-Anfrage je Konto für alle Auslöser; sie setzt
    // beide bisherigen Merker der Installation.
    final healthAuthorization = HealthAuthorization(
      platform: health,
      activityImportRequested: InstallationHealthImportAuthorizationFlag(
        installDb,
      ),
      weightReadRequested: InstallationHealthImportAuthorizationFlag(
        installDb,
        key: InstallationHealthImportAuthorizationFlag.weightReadKey,
      ),
    );
    final cardioHealth = CardioHealthExporter(
      store: store,
      repository: cardio,
      platform: nativeFeatures,
      authorization: healthAuthorization,
    );
    final nutrition = NutritionRepository(
      store: store,
      online: online ? ApiNutritionOnlineProvider(api) : null,
      capture: capture,
      scheduleProjection: training.readScheduleProjection,
      localFoods: BlsFoodCatalog(),
    );
    final energyCalculator = EnergyCalculatorFeature(
      nutrition: nutrition,
      body: body,
      personalData: personalData,
      observed: _observedExpenditure(api, online: online),
    );
    final measurementImports = _measurementImports(
      body: body,
      authorization: healthAuthorization,
      installation: installDb,
      isActive: scopeActive,
    );
    final healthImport = _healthImporter(
      store: store,
      cardio: cardio,
      authorization: healthAuthorization,
      isActive: scopeActive,
    );
    final bodyViewModel = BodyViewModel(
      body,
      trainingPreferences: training.preferences,
      health: CheckInHealthCoordinator(
        platform: health,
        accountId: session.userId,
        authorization: healthAuthorization,
      ),
      measurementImports: measurementImports,
      recoveryChanges: healthImport?.recoveryChanges,
      energyCalculator: energyCalculator,
      photos: ProgressPhotosViewModel(
        store: photoFolders.storeFor(session.userId),
        capture: capture,
        openSettings: nativeFeatures.openSettings,
      ),
    );
    final nutritionViewModel = NutritionViewModel(
      repository: nutrition,
      aiConsent: aiConsent,
      dictation: dictation,
      localDate: DateTime.now().toIso8601String().substring(0, 10),
      energyCalculator: energyCalculator,
      personalData: personalData,
      healthAccess: healthImport == null
          ? null
          : NutritionHealthAccess(
              requested: () => healthImport.accessRequested,
              request: () async {
                await healthImport.requestAccessAndRun();
                return healthImport.accessRequested;
              },
            ),
    );
    final syncScheduler = SyncForegroundScheduler(
      synchronize: () => nextScope.synchronize(),
      isActive: scopeActive,
    );
    final healthViewModel = HealthReviewViewModel(
      HealthReviewCoordinator(
        store: store,
        bodyRepository: body,
        platform: health,
        accountId: session.userId,
        authorization: healthAuthorization,
        currentSessionIdentity: () {
          if (!scopeActive()) {
            return null;
          }
          return HealthSessionIdentity(
            accountId: session.userId,
            generation: generation,
          );
        },
      ),
      trainingPreferences: training.preferences,
    );
    final progressViewModel = ProgressViewModel(
      InsightsRepository(api, store: store),
    );
    final healthWorkoutExport = _healthWorkoutExporter(
      store: store,
      workouts: healthViewModel.coordinator,
      cardioHealth: cardioHealth,
      cardio: cardio,
      installDb: installDb,
      isActive: scopeActive,
    );
    activeWorkout.onWorkoutFinished = healthWorkoutExport?.afterUserFinished;
    cardioSession.onSessionFinished = healthWorkoutExport?.afterUserFinished;
    // Aufzeichnungen der Uhr (#845) wie am iPhone beendete Einheiten. Der
    // Import läuft ohne Nutzeraktion, deshalb sichert er nur automatisch und
    // fragt nie nach Health-Berechtigungen.
    final watchRecordings = switch (watch) {
      final WatchRecordingPlatform platform => WatchRecordingImporter(
        platform: platform,
        cardio: cardio,
        onImported: healthWorkoutExport?.run,
        isActive: scopeActive,
      ),
      _ => null,
    };
    nextScope = AccountScope(
      session: session,
      generation: generation,
      api: api,
      database: db,
      store: store,
      sync: sync,
      syncScheduler: syncScheduler,
      isSessionActive: scopeActive,
      online: online,
      aiConsent: aiConsent,
      healthConsent: healthConsent,
      healthAuthorization: healthAuthorization,
      personalData: personalData,
      bodyViewModel: bodyViewModel,
      training: training,
      restSettings: restSettings,
      activeWorkout: activeWorkout,
      cardio: cardio,
      cardioSession: cardioSession,
      cardioHealth: cardioHealth,
      nutritionViewModel: nutritionViewModel,
      healthViewModel: healthViewModel,
      progressViewModel: progressViewModel,
      healthImport: healthImport,
      healthWorkoutExport: healthWorkoutExport,
      measurementImports: measurementImports,
      trainingLiveActivity: TrainingLiveActivityCoordinator(
        activeWorkout: activeWorkout,
        platform: nativeFeatures,
        preferences: training.preferences,
        setCommands: setCommands,
        isSessionActive: scopeActive,
      ),
      watchSession: _watchSession(
        cardio: cardio,
        cardioSession: cardioSession,
        activeWorkout: activeWorkout,
        training: training,
        authorization: healthAuthorization,
        isActive: scopeActive,
      ),
      nativeLifecycle: NativeFeatureLifecycleCoordinator(
        installationDatabase: installDb,
        body: bodyViewModel,
        nutrition: nutritionViewModel,
        snapshots: snapshots,
        haptics: haptics,
        isSessionActive: scopeActive,
        todayWidget: TodayWidgetPublisher(
          training: training,
          nutrition: nutrition,
        ),
      ),
    );
    nextScope.watchRecordings = watchRecordings;
    nextScope.trainingImport = TrainingImportRepository(
      picker: nativeFeatures,
      service: ApiTrainingImportService(api),
      training: training,
      consent: aiConsent,
    );
    nextScope.watchSession?.setCommands = setCommands;
    nextScope.liveSetCommands = LiveSetCommandRunner(
      platform: nativeFeatures.liveSets,
      commands: setCommands,
      liveActivity: nextScope.trainingLiveActivity,
      isSessionActive: scopeActive,
    );
    nextScope.reminders = _remindersFor(nextScope);
    activeWorkout.setConfirmations = nextScope.yearReview;
    account = nextScope;
    nextScope.nativeLifecycle.activate();
    // Zählt die Vordergrundphasen ab sofort mit: Verlässt der Nutzer die App
    // während des ersten Pulls, gibt dieser die Übernahme von Gewicht und
    // Taille nicht frei.
    nextScope.measurementImports?.activate();
    _loadHealthConsent(healthConsent, online: online);
    // Admins sehen, wie viele Konten auf ihre Löschung warten.
    unawaited(refreshDeletionRequests());
    unawaited(nextScope.personalData.ready);
    // Der Apple-Health-Import startet nach dem ersten Sync-Versuch, damit
    // gezogene Tage und Einheiten anderer Geräte schon lokal liegen; danach
    // läuft er bei jeder Rückkehr in die App.
    unawaited(
      nextScope.syncScheduler.start().whenComplete(() {
        if (scopeActive()) {
          nextScope.healthImport?.activate();
          nextScope.healthWorkoutExport?.activate();
          nextScope.watchRecordings?.activate();
        }
      }),
    );
    unawaited(nextScope.cardioSession.load());
    final workoutLoaded = nextScope.activeWorkout.load();
    unawaited(
      workoutLoaded.whenComplete(() async {
        await nextScope.trainingLiveActivity.activate();
        if (scopeActive()) nextScope.liveSetCommands?.activate();
      }),
    );
    // Erst mit geladenem Training steht fest, ob gerade eines läuft.
    unawaited(
      workoutLoaded.whenComplete(() {
        if (scopeActive()) unawaited(nextScope.reminders?.activate());
      }),
    );
    _activateWatchWhenLoaded(nextScope, generation, workoutLoaded);
    state = online
        ? MobileAuthState.signedIn
        : MobileAuthState.offlineKnownUser;
    unawaited(_retryPendingNativeRoute(nextScope, generation));
  }

  ReminderScheduler _remindersFor(AccountScope scope) => ReminderScheduler(
    platform: reminderPlatform,
    repository: ReminderRepository(
      training: scope.training,
      weekReview: LocalWeekReviewSource(
        training: scope.training,
        nutrition: scope.nutritionViewModel.repository,
        body: scope.bodyViewModel.repository,
        cardio: scope.cardio,
      ),
      yearReview: scope.yearReview,
    ),
    isActive: scope.isSessionActive,
    workoutChanges: scope.activeWorkout,
    activeWorkoutId: () => scope.activeWorkout.active?.workoutId,
  );

  Future<void> _retryPendingNativeRoute(
    AccountScope scope,
    int generation,
  ) async {
    try {
      final route = await nativeFeatures.readPendingRoute();
      if (route == null ||
          _disposed ||
          !identical(account, scope) ||
          _sessionGeneration != generation ||
          !scope.isSessionActive()) {
        return;
      }
      final nowUtc = DateTime.now().toUtc();
      final createdAtUtc = DateTime.fromMillisecondsSinceEpoch(
        route.createdAtUtcEpochMilliseconds,
        isUtc: true,
      );
      final age = nowUtc.difference(createdAtUtc);
      if (age.isNegative || age > const Duration(minutes: 10)) {
        // Ask Swift to validate the current stored value; a new route may have
        // replaced this one since readPendingRoute completed.
        await nativeFeatures.retryPendingRoute();
        return;
      }
      if (_disposed ||
          !identical(account, scope) ||
          _sessionGeneration != generation ||
          !scope.isSessionActive()) {
        return;
      }
      await nativeFeatures.retryPendingRoute();
    } catch (_) {
      // Keep a valid route queued when the native bridge is temporarily unavailable.
    }
  }

  Future<void> _onSessionRejected(
    int generation,
    SessionRejection reason,
  ) async {
    final api = _api;
    final accountId = account?.session.userId;
    if (_disposed ||
        api == null ||
        accountId == null ||
        generation != _sessionGeneration) {
      return;
    }
    final apiOrigin = api.configuration.canonicalApiOrigin;
    await _closeCurrentAccount();
    if (_disposed || generation + 1 != _sessionGeneration) return;
    _api = null;
    await _handleSessionRejection(
      reason,
      accountId: accountId,
      apiOrigin: apiOrigin,
    );
    if (!_disposed) notifyListeners();
  }

  /// Reagiert auf einen abgelehnten Refresh, nachdem das Konto geschlossen
  /// ist: beim Start wie während der Nutzung.
  Future<void> _handleSessionRejection(
    SessionRejection reason, {
    required String accountId,
    required String apiOrigin,
  }) async {
    switch (reason) {
      case SessionRejection.accountDeleted:
        await _removeDeletedAccount(accountId, apiOrigin: apiOrigin);
      case SessionRejection.accountDeactivated:
        await _markAccountLocked(accountId);
      case SessionRejection.expired:
        await _clearCheckpoint(apiOrigin);
        _showSignedOut(_sessionExpiredMessage);
    }
  }

  /// Gesperrtes Konto: Der Checkpoint bleibt, damit der nächste Start den
  /// Refresh erneut versucht und eine spätere Löschung noch ankommt.
  Future<void> _markAccountLocked(String accountId) async {
    try {
      await _lockedAccounts.mark(accountId);
    } catch (_) {
      // Ohne Merker öffnet ein Start ohne Verbindung das Konto offline.
    }
    _showSignedOut(_accountLockedMessage);
  }

  /// Gelöschtes Konto: entfernt nur dessen Fotos und lokale Datenbank, dann
  /// den Checkpoint. Scheitert das Entfernen, versucht es der nächste Start
  /// erneut, auch wenn eine Anmeldung den Checkpoint inzwischen ersetzt hat.
  Future<void> _removeDeletedAccount(
    String accountId, {
    required String apiOrigin,
  }) async {
    // Vorher sperren: Scheitert das Entfernen, öffnet ein Start ohne
    // Verbindung das gelöschte Konto nicht offline.
    try {
      await _lockedAccounts.mark(accountId);
    } catch (_) {
      // Das Entfernen unten versucht es trotzdem.
    }
    try {
      await _pendingRemovals.add(accountId);
    } catch (_) {
      // Bis zur nächsten Anmeldung weist nur der Checkpoint darauf hin.
      _unrecordedRemovals.add(accountId);
    }
    try {
      await _removeAccountData(accountId);
    } catch (_) {
      _showSignedOut(_accountDeletedCleanupPendingMessage);
      return;
    }
    await _clearCheckpoint(apiOrigin);
    try {
      await _lockedAccounts.clear();
    } catch (_) {
      // Der Merker nennt nur ein Konto, das es nicht mehr gibt.
    }
    _showSignedOut(_accountDeletedMessage);
  }

  Future<void> _removeAccountData(String accountId) async {
    await photoFolders.deleteForAccount(accountId);
    await accountDatabaseDeleter(accountId);
    _unrecordedRemovals.remove(accountId);
    try {
      await _pendingRemovals.remove(accountId);
    } catch (_) {
      // Der nächste Start entfernt noch einmal, was es nicht mehr gibt.
    }
  }

  /// Vor jeder Anmeldung: Sie ersetzt den Checkpoint, den letzten Hinweis auf
  /// einen nirgends gespeicherten Löschauftrag. Wirft, wenn er sich weiter
  /// nicht speichern lässt; die Anmeldung endet dann vorher.
  Future<void> _recordRemovals() async {
    for (final accountId in _unrecordedRemovals.toList()) {
      await _pendingRemovals.add(accountId);
      _unrecordedRemovals.remove(accountId);
    }
  }

  /// Vor dem Öffnen eines Kontos, damit keines der Daten offen ist. Über das
  /// Konto des Checkpoints entscheidet danach die Antwort des Servers. Ist der
  /// Checkpoint nicht lesbar, entfernt dieser Start nichts.
  Future<void> _retryPendingRemovals(ApiClient api) async {
    try {
      final current = await _checkpointAccountId(api);
      for (final accountId in await _pendingRemovals.all()) {
        if (accountId == current) continue;
        try {
          await _removeAccountData(accountId);
        } catch (_) {
          // Der Merker bleibt für den nächsten Start.
        }
      }
    } catch (_) {
      // Ohne lesbaren Checkpoint startet die App trotzdem.
    }
  }

  /// Konto des gespeicherten Checkpoints; null, wenn er fehlt oder
  /// unbrauchbar ist. Wirft, wenn er sich nicht lesen lässt.
  Future<String?> _checkpointAccountId(ApiClient api) async {
    final bytes = await secureSessions.readCheckpoint(
      api.configuration.canonicalApiOrigin,
    );
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return api.restoreSecureCheckpoint(bytes).userId.toLowerCase();
    } on FormatException {
      return null;
    }
  }

  Future<void> _clearCheckpoint(String apiOrigin) async {
    try {
      await secureSessions.clearCheckpoint(apiOrigin);
    } catch (_) {
      // The stored token is already rejected by the server.
    }
  }

  void _showSignedOut(String message) {
    state = MobileAuthState.signedOut;
    statusMessage = null;
    errorTarget = AuthErrorTarget.form;
    errorMessage = message;
  }

  ApiClient _newApi() => apiFactory(
    ApiConfiguration(
      apiOrigin: configuration.api,
      allowInsecureLoopbackForDevelopment:
          configuration.api.scheme == 'http' && kDebugMode,
    ),
  );

  /// Läuft vor dem Entsorgen eines offenen Kontos. Die App schließt hier die
  /// Vollbilder im Root-Navigator, die sonst gegen den entsorgten Scope
  /// bauen und ihn beim Schließen noch ansprechen würden.
  Future<void> Function()? beforeAccountClose;

  Future<void> _closeCurrentAccount({bool closeApi = true}) async {
    final current = account;
    if (current != null) {
      try {
        await beforeAccountClose?.call();
      } catch (_) {
        // Das Schließen der Oberfläche darf das Abmelden nicht verhindern.
      }
    }
    account = null;
    _sessionGeneration++;
    if (current != null) await current.dispose(closeApi: closeApi);
  }

  @override
  void dispose() {
    _disposed = true;
    final current = account;
    account = null;
    final api = _api;
    _api = null;
    final installationDatabase = _installationDatabase;
    _installationDatabase = null;
    if (current == null) {
      api?.close();
      installationDatabase?.close();
    } else {
      unawaited(
        current
            .dispose(closeApi: false)
            .whenComplete(() async {
              api?.close();
              await installationDatabase?.close();
            })
            .catchError((Object _) async {
              api?.close();
              await installationDatabase?.close();
            }),
      );
    }
    shell.dispose();
    super.dispose();
  }
}

/// Merkt sich in der Installationsdatenbank das zuletzt als gesperrt
/// gemeldete Konto, damit ein Start ohne Verbindung es nicht offline öffnet.
class _LockedAccountMarker {
  const _LockedAccountMarker(this.database);

  static const key = 'locked-account-id';

  final LocalDatabase? database;

  Future<bool> isLocked(String accountId) async {
    final db = database;
    if (db == null) return false;
    final row = await (db.select(
      db.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value == accountId.toLowerCase();
  }

  Future<void> mark(String accountId) async {
    final db = database;
    if (db == null) return;
    await db
        .into(db.installationMetadata)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(
            key: key,
            value: accountId.toLowerCase(),
          ),
        );
  }

  Future<void> clear() async {
    final db = database;
    if (db == null) return;
    await (db.delete(
      db.installationMetadata,
    )..where((table) => table.key.equals(key))).go();
  }
}

/// Merkt sich je gelöschtem Konto, dass seine Daten vom Gerät müssen,
/// unabhängig von Checkpoint und Sperre, die eine Anmeldung ersetzt. Erster Ort
/// ist die Installationsdatenbank; nimmt sie den Auftrag nicht an, geht er in
/// den Schlüsselbund.
class _PendingAccountRemovals {
  const _PendingAccountRemovals(this.database, this.keychain);

  static const _prefix = 'remove-account:';

  final LocalDatabase? database;
  final PendingRemovalPlatform? keychain;

  /// Aufträge beider Orte; ist einer nicht lesbar, zählt der andere.
  Future<Set<String>> all() async {
    final ids = <String>{};
    for (final read in [_readDatabase, _readKeychain]) {
      try {
        ids.addAll(await read());
      } catch (_) {
        // Der andere Ort zählt.
      }
    }
    return ids;
  }

  /// Ob ein Auftrag für das Konto besteht. Anders als bei [all] zählt ein
  /// nicht lesbarer Ort nicht als leer: Ohne Treffer am anderen wirft es.
  Future<bool> contains(String accountId) async {
    final id = accountId.toLowerCase();
    final bool inDatabase;
    try {
      inDatabase = (await _readDatabase()).contains(id);
    } catch (_) {
      if ((await _readKeychain()).contains(id)) return true;
      rethrow;
    }
    return inDatabase || (await _readKeychain()).contains(id);
  }

  Future<List<String>> _readDatabase() async {
    final db = database;
    if (db == null) return const [];
    final rows = await (db.select(
      db.installationMetadata,
    )..where((table) => table.key.like('$_prefix%'))).get();
    return [for (final row in rows) row.value];
  }

  Future<List<String>> _readKeychain() async =>
      await keychain?.readPendingRemovals() ?? const [];

  /// Wirft nur, wenn beide Orte den Auftrag ablehnen.
  Future<void> add(String accountId) async {
    final id = accountId.toLowerCase();
    try {
      await _addToDatabase(id);
    } catch (_) {
      final fallback = keychain;
      if (fallback == null) rethrow;
      await fallback.addPendingRemoval(id);
    }
  }

  Future<void> _addToDatabase(String id) async {
    final db = database;
    if (db == null) throw StateError('App storage is not ready.');
    await db
        .into(db.installationMetadata)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(key: '$_prefix$id', value: id),
        );
  }

  /// Entfernt den Auftrag aus beiden Orten, auch wenn einer davon scheitert;
  /// dessen Fehler kommt danach.
  Future<void> remove(String accountId) async {
    final id = accountId.toLowerCase();
    try {
      await _removeFromDatabase(id);
    } finally {
      await keychain?.removePendingRemoval(id);
    }
  }

  Future<void> _removeFromDatabase(String id) async {
    final db = database;
    if (db == null) return;
    await (db.delete(
      db.installationMetadata,
    )..where((table) => table.key.equals('$_prefix$id'))).go();
  }
}

class AccountScope {
  AccountScope({
    required this.session,
    required this.generation,
    required this.api,
    required this.database,
    required this.store,
    required this.sync,
    required this.syncScheduler,
    required this.isSessionActive,
    required this.online,
    required this.aiConsent,
    required this.healthConsent,
    required this.healthAuthorization,
    required this.personalData,
    required this.bodyViewModel,
    required this.training,
    required this.restSettings,
    required this.activeWorkout,
    required this.cardio,
    required this.cardioSession,
    required this.cardioHealth,
    required this.nutritionViewModel,
    required this.healthViewModel,
    required this.progressViewModel,
    required this.nativeLifecycle,
    required this.trainingLiveActivity,
    this.healthImport,
    this.watchSession,
    this.healthWorkoutExport,
    this.measurementImports,
  }) {
    // Übernommene Serverdaten können einen Anlass erledigt oder die Werte im
    // Widget geändert haben, egal welche Stelle den Lauf gestartet hat.
    sync.onServerStateApplied = () {
      reminders?.requestRefresh();
      nativeLifecycle.onSyncFinished();
      // Ein offenes Training folgt dem Wiederholungsziel des Plans, auch wenn
      // ein Pull nach den ersten Seiten abbricht.
      training.notifyExternalPlanChange();
      // Ebenso laden offene Listen mit Cardio-Einheiten, etwa das Tagebuch,
      // Einheiten anderer Geräte neu.
      cardio.notifyExternalChange();
    };
    _syncStatusTracker = SyncStatusTracker(store: store);
    syncStatusLoaded = _syncStatusTracker.load();
    _localCommitSubscription = store.committedMutations.listen((mutation) {
      if (mutation.accountId == session.userId && isSessionActive()) {
        _syncStatusTracker.scheduleRefresh();
        unawaited(syncScheduler.onLocalCommit());
      }
    });
  }
  final ApiSession session;

  /// Admin der Kontoverwaltung, wie der Server es zuletzt gemeldet hat.
  /// `refreshAccountRole` hält den Wert aktuell, ohne das Konto neu zu öffnen.
  late final ValueNotifier<bool> accountOperator = ValueNotifier(
    session.isAccountOperator,
  );

  /// Konten, die auf ihre Löschung warten; nur für Admins der
  /// Kontoverwaltung, sonst 0 (`MobileAuthController.refreshDeletionRequests`).
  final ValueNotifier<int> pendingDeletionRequests = ValueNotifier(0);
  final int generation;
  final ApiClient api;
  final LocalDatabase database;
  final LocalSyncStore store;
  final SyncRepository sync;
  final SyncForegroundScheduler syncScheduler;
  final bool Function() isSessionActive;
  final bool online;

  /// Zustimmung zur KI-Auswertung durch OpenAI; nur für dieses Konto.
  final AiConsentRepository aiConsent;

  /// Einwilligung in die Verarbeitung von Gesundheitsdaten; nur für dieses
  /// Konto. `false` zeigt den Einwilligungsbildschirm vor der Shell.
  final HealthConsentRepository healthConsent;

  /// Die gemeinsame Apple-Health-Anfrage dieses Kontos; der Abschnitt
  /// „Verbindung“ und alle Health-Funktionen teilen sie.
  final HealthAuthorization healthAuthorization;

  /// „Persönliche Daten“: Profil, Übernahme der alten Werte, Hinweis.
  final PersonalData personalData;
  final BodyViewModel bodyViewModel;
  final TrainingLogRepository training;

  /// Synchronisierte Pausenvorgaben (Aufwärmen, Normal) dieses Kontos.
  final TrainingRestSettingsSource restSettings;
  final ActiveWorkoutController activeWorkout;

  /// Cardio-Einheiten, Entwurf und Einstellungen (`cardio.preferences`).
  final CardioRepository cardio;

  /// Laufende Cardio-Einheit mit Pulsgurt.
  final CardioSessionController cardioSession;

  /// Export von Cardio-Einheiten nach Apple Health.
  final CardioHealthExporter cardioHealth;
  final NutritionViewModel nutritionViewModel;
  final HealthReviewViewModel healthViewModel;
  final ProgressViewModel progressViewModel;
  final NativeFeatureLifecycleCoordinator nativeLifecycle;
  final TrainingLiveActivityCoordinator trainingLiveActivity;

  /// Automatischer Import aus Apple Health; null ohne Apple Health.
  final HealthActivityImporter? healthImport;

  /// Apple Watch der laufenden Einheit; null ohne Watch-Unterstützung.
  final WatchSessionCoordinator? watchSession;

  /// Übernahme der Aufzeichnungen der Uhr (#845); null ohne Uhr. Wird direkt
  /// nach dem Anlegen gesetzt, damit der Konstruktor nicht weiter wächst.
  WatchRecordingImporter? watchRecordings;

  /// Übernahme von Plänen aus Screenshots (#1338). Wird direkt nach dem
  /// Anlegen gesetzt.
  TrainingImportRepository? trainingImport;

  /// „Satz erledigt“ der Live-Aktivität (#1188). Wird direkt nach dem Anlegen
  /// gesetzt.
  LiveSetCommandRunner? liveSetCommands;

  /// Lokale Erinnerungen (#1152). Wird direkt nach dem Anlegen gesetzt.
  ReminderScheduler? reminders;

  /// Automatisches Sichern von Trainings in Apple Health; null ohne Apple
  /// Health.
  final HealthWorkoutAutoExporter? healthWorkoutExport;

  /// Abgleich von Gewicht und Taille mit Apple Health.
  final HealthMeasurementImports? measurementImports;

  /// Automatische Übernahme des Gewichts aus Apple Health.
  HealthWeightSync? get healthWeight => measurementImports?.weight;

  /// „Erste Schritte“ für ein neues Konto auf diesem Gerät (#1153).
  late final FirstSteps firstSteps = FirstSteps(
    store: store,
    training: training,
    body: bodyViewModel.repository,
    nutrition: nutritionViewModel.repository,
  );

  /// Daten und Bestätigungen des Jahresrückblicks; eine Quelle für Übersicht,
  /// Statistik und laufendes Training, damit alle jede Änderung erfahren.
  late final YearReviewSource yearReview = LocalYearReviewSource(
    training: training,
    cardio: cardio,
    onHandled: () => reminders?.requestRefresh(),
  );

  /// Öffentliche Teilen-Links dieses Kontos; nur online, nicht im Sync. Ein
  /// gemeinsamer Stand, damit „Mehr“ die Zahl aktiver Links kennt.
  late final ShareLinkRepository shareLinks = ApiShareLinkRepository(
    api: api,
    online: online,
  );

  /// Verbundene KI-Assistenten dieses Kontos; nur online, nicht im Sync. Ein
  /// gemeinsamer Stand für „Mehr“, den Screen „KI-Assistent“ und den Hinweis.
  late final AssistantConnections assistants = AssistantConnections(
    api: api,
    online: online,
    onConnected: () =>
        store.writeSyncMetadata(assistantPromptStateKey, assistantPromptDone),
  );
  ({Future<SyncRunReport> run, bool takesOver})? _syncInFlight;
  late final StreamSubscription<LocalMutation> _localCommitSubscription;
  late final SyncStatusTracker _syncStatusTracker;

  /// Letzter Sync-Zeitpunkt, wartende Änderungen und Schreibgerät-Status.
  ValueListenable<SyncStatus> get syncStatus => _syncStatusTracker;

  /// Zählt wartende Änderungen und Konflikte neu, etwa nachdem der Nutzer
  /// Konflikte unter „Sync & Gerät“ aufgelöst hat.
  Future<void> refreshSyncStatus() async {
    if (!isSessionActive()) return;
    await _syncStatusTracker.refreshPending();
    nativeLifecycle.onSyncFinished();
    // „Sync & Gerät“ zieht und löst Konflikte am Profil vorbei auf.
    await personalData.refresh();
    reminders?.requestRefresh();
  }

  /// Hält fest, dass dieses Gerät nach einer Übergabe das Schreibgerät ist.
  void markThisDeviceWriter() {
    if (isSessionActive()) _syncStatusTracker.markWriter();
  }

  /// Abgeschlossen, sobald der gespeicherte Stand in [syncStatus] steht.
  late final Future<void> syncStatusLoaded;

  /// Synchronisiert. Mit [takeOverWriting] übernimmt dieses Gerät den
  /// Schreibzugriff, sofern der Server keine Übergabe vom bisherigen Gerät
  /// verlangt.
  Future<SyncRunReport> synchronize({bool takeOverWriting = false}) {
    if (!isSessionActive()) {
      throw StateError('This account scope is no longer active.');
    }
    return _synchronizeIfWritable(takeOverWriting: takeOverWriting);
  }

  Future<SyncRunReport> _synchronizeIfWritable({
    bool takeOverWriting = false,
  }) async {
    final frozen = await store.readSyncMetadata('local-writes-frozen');
    if (!isSessionActive()) {
      throw StateError('This account scope is no longer active.');
    }
    if (frozen == true) {
      syncScheduler.pause();
      return const SyncRunReport(
        state: SyncRunState.busy,
        pushed: 0,
        pulledBatches: 0,
      );
    }
    syncScheduler.allow();
    final active = _syncInFlight;
    // Eine Übernahme darf nicht im Lauf ohne Übernahme aufgehen: Das
    // Repository hängt sie an diesen an und liefert ihren eigenen Bericht.
    if (active != null && (!takeOverWriting || active.takesOver)) {
      return active.run;
    }
    final run = _synchronizeAndRefresh(takeOverWriting: takeOverWriting);
    _syncInFlight = (run: run, takesOver: takeOverWriting);
    return run.whenComplete(() {
      if (identical(_syncInFlight?.run, run)) _syncInFlight = null;
    });
  }

  Future<void> onForeground() => syncScheduler.onForeground();

  Future<SyncRunReport> _synchronizeAndRefresh({
    bool takeOverWriting = false,
  }) async {
    // Vordergrundphase beim Start: Ein Pull, der die App im Hintergrund
    // überdauert, gilt nicht für die Übernahme aus Apple Health danach.
    // Ein Lauf, den etwa der Sync-Bildschirm direkt im Repository begann,
    // hat eine unbekannte Startphase; sein Pull zählt nicht, die Übernahme
    // folgt dem nächsten eigenen Sync.
    final onPullCompleted =
        sync.joinsRunningSync(takeOverWriting: takeOverWriting)
        ? null
        : measurementImports?.beginPull();
    final report = await sync.synchronize(takeOverWriting: takeOverWriting);
    if (!isSessionActive()) return report;
    await _syncStatusTracker.recordRun(report, DateTime.now());
    // Vor dem Profil und vor dem Gewicht aus Apple Health: Sonst blitzte der
    // Hinweis auf fehlende Daten auf, und ein neues Konto mit Waage gälte als
    // bestehend.
    await firstSteps.onSyncFinished(pulled: report.pullCompleted);
    // Ein vollständiger Pull bestätigt den Profilstand; die Übernahme der
    // alten Werte geht danach weiter.
    await personalData.onSyncFinished(pulled: report.pullCompleted);
    // Nach dem ersten vollständigen Pull übernimmt die App einmal die
    // Gerätevorlagen (#837); danach zeigt sie gezogene Vorlagen.
    await cardio.preferences.templates.onSyncFinished(
      pullCompleted: report.pullCompleted,
    );
    // Gewicht und Taille aus Apple Health erst nach dem Pull: Sonst
    // überschriebe ein lokal angelegter Tag beim Pull eine Eingabe anderer
    // Geräte.
    if (report.pullCompleted && onPullCompleted != null) {
      unawaited(onPullCompleted());
    }
    if ({
      SyncRunState.idle,
      SyncRunState.synced,
      SyncRunState.retryPending,
      SyncRunState.inactiveClient,
    }.contains(report.state)) {
      // GPS-Strecken bestätigter Einheiten hochladen (#823); die Warteschlange
      // liegt in der Datenbank und übersteht Neustarts.
      unawaited(cardio.tracks.uploadPending());
      // Serverbestätigte, geänderte oder gelöschte Trainings nach Apple Health.
      if (report.pushed > 0 || report.pulledBatches > 0) {
        unawaited(healthWorkoutExport?.run());
      }
      await Future.wait([
        bodyViewModel.load(),
        nutritionViewModel.load(),
        activeWorkout.load(),
      ]);
    }
    return report;
  }

  Future<void> dispose({bool closeApi = true}) async {
    // Zuerst: Danach entsteht kein Foto mehr, auch wenn die Kamera noch
    // offen ist und das Konto gleich gelöscht wird.
    await bodyViewModel.photos?.close();
    await _localCommitSubscription.cancel();
    firstSteps.dispose();
    await personalData.dispose();
    _syncStatusTracker.dispose();
    await reminders?.dispose();
    await liveSetCommands?.dispose();
    await trainingLiveActivity.dispose();
    await healthImport?.dispose();
    await watchSession?.dispose();
    await watchRecordings?.dispose();
    await healthWorkoutExport?.dispose();
    await measurementImports?.dispose();
    await cardioSession.close();
    cardioSession.dispose();
    cardio.tracks.dispose();
    activeWorkout.dispose();
    await syncScheduler.dispose();
    // Eine angehängte Übernahme wartet selbst auf den Lauf davor.
    final syncRun = _syncInFlight?.run;
    if (syncRun != null) {
      try {
        await syncRun;
      } catch (_) {
        // Network failures do not prevent an old account scope from closing.
      }
    }
    await nativeLifecycle.disposeForSessionEnd();
    bodyViewModel.dispose();
    nutritionViewModel.dispose();
    healthViewModel.dispose();
    progressViewModel.dispose();
    aiConsent.dispose();
    healthConsent.dispose();
    accountOperator.dispose();
    pendingDeletionRequests.dispose();
    if (closeApi) api.close();
    await store.close();
  }
}
