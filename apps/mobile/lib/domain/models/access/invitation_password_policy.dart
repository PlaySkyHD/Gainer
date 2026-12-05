/// Passwortregeln des Servers (ASP.NET-Core-Identity-Standards), die die App
/// beim Annehmen einer Einladung vorab zeigt. Der Server prüft weiterhin
/// selbst; die App validiert nicht. Ein Test vergleicht die Werte mit
/// `contracts/fixtures/invitation-password-policy.json`, wie das Backend.
class PasswordPolicy {
  const PasswordPolicy({
    required this.requiredLength,
    required this.requiredUniqueChars,
    required this.requireDigit,
    required this.requireLowercase,
    required this.requireUppercase,
    required this.requireNonAlphanumeric,
  });

  final int requiredLength;
  final int requiredUniqueChars;
  final bool requireDigit;
  final bool requireLowercase;
  final bool requireUppercase;
  final bool requireNonAlphanumeric;

  /// Regeltext für den Hinweis unter dem Passwortfeld.
  String get rules {
    final parts = [
      'Mindestens $requiredLength Zeichen',
      if (requiredUniqueChars > 1)
        'mindestens $requiredUniqueChars verschiedene Zeichen',
      if (requireUppercase) 'ein Großbuchstabe (A–Z)',
      if (requireLowercase) 'ein Kleinbuchstabe (a–z)',
      if (requireDigit) 'eine Ziffer (0–9)',
      if (requireNonAlphanumeric) 'ein Sonderzeichen',
    ];
    final head = parts.take(parts.length - 1).join(', ');
    return parts.length == 1 ? '${parts.single}.' : '$head und ${parts.last}.';
  }

  @override
  bool operator ==(Object other) =>
      other is PasswordPolicy &&
      other.requiredLength == requiredLength &&
      other.requiredUniqueChars == requiredUniqueChars &&
      other.requireDigit == requireDigit &&
      other.requireLowercase == requireLowercase &&
      other.requireUppercase == requireUppercase &&
      other.requireNonAlphanumeric == requireNonAlphanumeric;

  @override
  int get hashCode => Object.hash(
    requiredLength,
    requiredUniqueChars,
    requireDigit,
    requireLowercase,
    requireUppercase,
    requireNonAlphanumeric,
  );
}

/// Ändert sich die Politik, gemeinsam mit der Fixture und dem Backend ändern.
const invitationPasswordPolicy = PasswordPolicy(
  requiredLength: 6,
  requiredUniqueChars: 1,
  requireDigit: true,
  requireLowercase: true,
  requireUppercase: true,
  requireNonAlphanumeric: true,
);

/// „Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), …“
final invitationPasswordRules = invitationPasswordPolicy.rules;
