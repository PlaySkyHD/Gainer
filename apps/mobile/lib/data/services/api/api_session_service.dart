import '../../models/api/api_models.dart';
import '../auth/passkey_ceremony.dart';
import '../platform/platform_ports.dart';
import 'api_client.dart';

/// Die Einladung ist angenommen und ihr Token verbraucht, aber die neue
/// Session ließ sich nicht bestätigen. Ein erneuter Versuch mit dem Link
/// scheitert; die Person meldet sich mit E-Mail und neuem Passwort an.
class InvitationAcceptedWithoutSessionException implements Exception {
  const InvitationAcceptedWithoutSessionException();
}

/// Der Server hat den Refresh beim Start abgelehnt, weil das Konto des
/// Checkpoints gesperrt oder gelöscht ist. Der Checkpoint bleibt stehen;
/// der Aufrufer entscheidet über ihn und die lokalen Daten von [accountId].
class AccountSessionRejectedException implements Exception {
  const AccountSessionRejectedException({
    required this.reason,
    required this.accountId,
  });

  final SessionRejection reason;
  final String accountId;
}

/// Owns session bootstrap and keeps the device session's refresh token in the
/// platform's secure storage, bound to the API host.
class ApiSessionService {
  ApiSessionService({
    required this.api,
    required this.secureStorage,
    this.deviceName = defaultDeviceName,
  });

  static const defaultDeviceName = 'Gainer iPhone';

  final ApiClient api;
  final SecureSessionPlatform secureStorage;
  final String deviceName;

  Future<ApiSession?> restore() async {
    final bytes = await secureStorage.readCheckpoint(
      api.configuration.canonicalApiOrigin,
    );
    if (bytes == null || bytes.isEmpty) return null;

    late ApiSessionCheckpoint checkpoint;
    try {
      checkpoint = api.restoreSecureCheckpoint(bytes);
    } on FormatException {
      await _clearLocalSession();
      return null;
    }
    _persistRotations(checkpoint);

    final session = await api.getSession();
    final rejection = api.sessionRejection;
    if (session == null && rejection != null && rejection.concernsAccount) {
      api.onRefreshTokenRotated = null;
      throw AccountSessionRejectedException(
        reason: rejection,
        accountId: checkpoint.userId,
      );
    }
    if (session == null || session.userId != checkpoint.userId) {
      await _clearLocalSession();
      return null;
    }
    return session;
  }

  /// Restores the stored device session without contacting the API, so a
  /// known account can open offline. Returns null without a usable checkpoint.
  Future<ApiSessionCheckpoint?> restoreOffline() async {
    final bytes = await secureStorage.readCheckpoint(
      api.configuration.canonicalApiOrigin,
    );
    if (bytes == null || bytes.isEmpty) return null;
    final checkpoint = api.restoreSecureCheckpoint(bytes);
    _persistRotations(checkpoint);
    return checkpoint;
  }

  Future<ApiSession> login(String email, String password) async {
    await _clearLocalSession();
    try {
      await api.login(
        ApiLoginRequest(
          email: email,
          password: password,
          deviceName: deviceName,
        ),
      );
      return await _confirmSession();
    } catch (_) {
      await _clearLocalSession();
      rethrow;
    }
  }

  /// Signs in with a passkey via the system sheet. Returns null when the user
  /// cancels; the previous local session is kept in that case.
  Future<ApiSession?> loginWithPasskey(PasskeyPlatform passkeys) async {
    final options = await api.passkeyRequestOptions();
    final request = PasskeyCeremony.assertionRequest(options.optionsJson);
    final assertion = await passkeys.assertPasskey(
      relyingPartyId: request.relyingPartyId,
      challenge: request.challenge,
    );
    if (assertion == null) return null;
    await _clearLocalSession();
    try {
      await api.loginWithPasskey(
        credentialJson: PasskeyCeremony.assertionJson(assertion),
        state: options.state,
        deviceName: deviceName,
      );
      return await _confirmSession();
    } catch (_) {
      await _clearLocalSession();
      rethrow;
    }
  }

  /// Creates a passkey for the signed-in account. Returns null when the user
  /// cancels the system sheet.
  Future<ApiPasskey?> registerPasskey(
    PasskeyPlatform passkeys, {
    String? name,
    String? password,
  }) async {
    final options = await api.passkeyCreationOptions(password: password);
    final request = PasskeyCeremony.creationRequest(options.optionsJson);
    final registration = await passkeys.createPasskey(
      relyingPartyId: request.relyingPartyId,
      challenge: request.challenge,
      userId: request.userId,
      userName: request.userName,
    );
    if (registration == null) return null;
    return api.registerPasskey(
      credentialJson: PasskeyCeremony.registrationJson(registration),
      state: options.state,
      name: name,
    );
  }

  Future<ApiSession> _confirmSession() async {
    final session = await api.getSession();
    if (session == null) {
      throw const ApiException(
        statusCode: 401,
        code: 'session_not_confirmed',
        message: 'Die Anmeldung konnte nicht bestätigt werden.',
      );
    }
    await _writeCheckpoint(session.userId, session.email);
    _persistRotations(
      ApiSessionCheckpoint(userId: session.userId, email: session.email),
    );
    return session;
  }

  /// Nimmt die Einladung an und meldet das neue Konto direkt an, genau wie
  /// [login]. Null, wenn ein älterer Server keine Session ausstellt; dann
  /// meldet sich die Person danach selbst an.
  Future<ApiSession?> acceptInvitation(String token, String password) async {
    // Vor der Annahme ist kein Konto angemeldet; den Checkpoint schreibt erst
    // die bestätigte Session.
    final tokens = await api.acceptInvitation(
      ApiAcceptInvitationRequest(
        token: token,
        password: password,
        startSession: true,
        deviceName: deviceName,
      ),
    );
    if (tokens == null) return null;
    try {
      return await _confirmSession();
    } catch (_) {
      await _clearLocalSession();
      throw const InvitationAcceptedWithoutSessionException();
    }
  }

  Future<void> logout() async {
    try {
      await api.logout();
    } finally {
      await _clearLocalSession();
    }
  }

  /// Every refresh rotates the token; the keychain must follow, or the next
  /// launch would present a token the server already replaced.
  void _persistRotations(ApiSessionCheckpoint checkpoint) {
    api.onRefreshTokenRotated = (_) =>
        _writeCheckpoint(checkpoint.userId, checkpoint.email);
  }

  Future<void> _writeCheckpoint(String userId, String email) =>
      secureStorage.writeCheckpoint(
        api.configuration.canonicalApiOrigin,
        api.createSecureCheckpoint(
          ApiSession(userId: userId, email: email, isAccountOperator: false),
        ),
      );

  Future<void> _clearLocalSession() async {
    api.onRefreshTokenRotated = null;
    api.clearTokens();
    await secureStorage.clearCheckpoint(api.configuration.canonicalApiOrigin);
  }
}
