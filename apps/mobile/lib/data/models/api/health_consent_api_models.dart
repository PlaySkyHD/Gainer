/// Einwilligung des Kontos in die Verarbeitung von Gesundheitsdaten
/// (`/api/v1/account/health-consent`).
class ApiHealthConsent {
  const ApiHealthConsent({
    required this.granted,
    required this.currentVersion,
    this.version,
    this.grantedAt,
    this.revokedAt,
  });

  factory ApiHealthConsent.fromJson(Map<String, dynamic> json) =>
      ApiHealthConsent(
        granted: json['granted'] as bool? ?? false,
        currentVersion: json['currentVersion'] as int? ?? 1,
        version: json['version'] as int?,
        grantedAt: _dateTime(json['grantedAt']),
        revokedAt: _dateTime(json['revokedAt']),
      );

  /// Nur für die aktuelle Fassung ohne späteren Widerruf wahr.
  final bool granted;

  /// Fassung, die die App beim Einwilligen sendet.
  final int currentVersion;
  final int? version;
  final DateTime? grantedAt;
  final DateTime? revokedAt;
}

DateTime? _dateTime(Object? value) => switch (value) {
  final String text => DateTime.tryParse(text),
  _ => null,
};
