/// Zustimmung des Kontos zur KI-Auswertung durch OpenAI
/// (`/api/v1/account/ai-consent`).
class ApiAiConsent {
  const ApiAiConsent({
    required this.granted,
    required this.currentVersion,
    this.version,
    this.grantedAt,
  });

  factory ApiAiConsent.fromJson(Map<String, dynamic> json) => ApiAiConsent(
    granted: json['granted'] as bool? ?? false,
    currentVersion: json['currentVersion'] as int? ?? 1,
    version: json['version'] as int?,
    grantedAt: switch (json['grantedAt']) {
      final String value => DateTime.tryParse(value),
      _ => null,
    },
  );

  /// Nur für die aktuelle Fassung des Hinweises wahr.
  final bool granted;

  /// Fassung, die die App im Dialog zeigt und beim Zustimmen sendet.
  final int currentVersion;
  final int? version;
  final DateTime? grantedAt;
}
