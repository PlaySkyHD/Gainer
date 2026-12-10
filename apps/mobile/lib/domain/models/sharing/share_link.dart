import 'package:flutter/foundation.dart';

/// Art eines Teilen-Links: ein beendetes Training, ein Tag oder eine
/// abgeschlossene Woche bzw. ein abgeschlossener Monat.
enum ShareLinkKind {
  workout('workout', 'Krafttraining', _workoutContents),
  day(
    'day',
    'Tag',
    '$_workoutContents, Kalorien, Makros, Wasser, Koffein, Schritte',
  ),
  week(
    'week',
    'Woche',
    'Training, Kalorien, Makros, Muskelübersicht, Einheiten',
  ),
  month('month', 'Monat', 'Kalender, Volumen, Grundübungen, Ernährung');

  const ShareLinkKind(this.wire, this.label, this.fixedContents);

  /// Wert im Vertrag (`kind`).
  final String wire;

  /// Bezeichnung in Sheet und Liste.
  final String label;

  /// Was die Seite immer zeigt, unabhängig von den Schaltern.
  final String fixedContents;

  static const _workoutContents =
      'Sätze, Gewichte, Muskelübersicht, Vergleich, Energie';

  /// Woche und Monat zeigen keine Notizen.
  bool get hasNotes => this == workout || this == day;

  /// Puls zeigen nur Training und Tag, und nur mit einer Pulsreihe.
  bool get hasHeartRate => this == workout || this == day;

  /// Schalter für den Mahlzeitenwert: „Mahlzeiten“ beim Tag, „Eiweißquellen“
  /// bei Woche und Monat, null beim Training.
  String? get mealsLabel => switch (this) {
    workout => null,
    day => 'Mahlzeiten',
    week || month => 'Eiweißquellen',
  };

  /// Null bei einer unbekannten Art.
  static ShareLinkKind? fromWire(Object? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

/// Gültigkeit eines neuen Links; Standard sind 30 Tage.
enum ShareLinkExpiry {
  sevenDays(7, '7 Tage'),
  thirtyDays(30, '30 Tage'),
  untilRevoked(null, 'Bis beendet');

  const ShareLinkExpiry(this.days, this.label);

  /// `expiresInDays` im Vertrag; null gilt, bis der Nutzer den Link beendet.
  final int? days;
  final String label;
}

/// Was ein Link geteilt hat: ein Training, ein Tag, eine Woche oder ein Monat.
@immutable
class ShareLinkTarget {
  const ShareLinkTarget.workout(String this.workoutId)
    : kind = ShareLinkKind.workout,
      localDate = null;

  /// [localDate] im Format `yyyy-MM-dd`.
  const ShareLinkTarget.day(String this.localDate)
    : kind = ShareLinkKind.day,
      workoutId = null;

  /// Eine abgeschlossene Woche ab ihrem Montag ([monday] `yyyy-MM-dd`).
  const ShareLinkTarget.week(String monday)
    : kind = ShareLinkKind.week,
      workoutId = null,
      localDate = monday;

  /// Ein abgeschlossener Monat ab seinem Ersten ([first] `yyyy-MM-dd`).
  const ShareLinkTarget.month(String first)
    : kind = ShareLinkKind.month,
      workoutId = null,
      localDate = first;

  const ShareLinkTarget._(this.kind, this.workoutId, this.localDate);

  /// Aus Listeneinträgen des Servers; die Art bestimmt, welcher Bezug zählt.
  factory ShareLinkTarget.of(
    ShareLinkKind kind, {
    String? workoutId,
    String? localDate,
  }) => ShareLinkTarget._(kind, workoutId, localDate);

  final ShareLinkKind kind;
  final String? workoutId;
  final String? localDate;
}

/// Ein- und ausblendbare Inhalte. Standard: Notizen und Körpergewicht aus,
/// Mahlzeiten und Puls an.
@immutable
class ShareLinkContents {
  const ShareLinkContents({
    this.notes = false,
    this.bodyWeight = false,
    this.meals = true,
    this.heartRate = true,
  });

  final bool notes;
  final bool bodyWeight;

  /// Mahlzeiten eines Tages bzw. Eiweißquellen von Woche und Monat; ein
  /// Training hat keine.
  final bool meals;

  /// Puls der geteilten Trainings (Training und Tag). Wirkt nur, wenn ein
  /// Training eine Pulsreihe hat; in der Liste steht der wirksame Wert.
  final bool heartRate;

  ShareLinkContents copyWith({
    bool? notes,
    bool? bodyWeight,
    bool? meals,
    bool? heartRate,
  }) => ShareLinkContents(
    notes: notes ?? this.notes,
    bodyWeight: bodyWeight ?? this.bodyWeight,
    meals: meals ?? this.meals,
    heartRate: heartRate ?? this.heartRate,
  );

  /// Feste Inhalte der [kind] und die eingeschalteten, etwa „Sätze, Gewichte,
  /// Muskelübersicht, Vergleich, Energie, Notizen, Puls“.
  String describe(ShareLinkKind kind) => [
    kind.fixedContents,
    if (notes && kind.hasNotes) 'Notizen',
    if (bodyWeight) 'Körpergewicht',
    if (kind.mealsLabel case final label? when meals) label,
    if (heartRate && kind.hasHeartRate) 'Puls',
  ].join(', ');
}

/// Höchstlänge des Anzeigenamens in UTF-16-Einheiten, wie der Server zählt
/// (ein Emoji zählt meist zwei).
const shareLinkDisplayNameMaxLength = 40;

/// Wahl im Teilen-Sheet für einen neuen Link.
@immutable
class ShareLinkDraft {
  const ShareLinkDraft({
    required this.target,
    this.expiry = ShareLinkExpiry.thirtyDays,
    this.contents = const ShareLinkContents(),
    this.displayName,
  });

  final ShareLinkTarget target;
  final ShareLinkExpiry expiry;
  final ShareLinkContents contents;

  /// Getrimmt; leer zählt als kein Name.
  final String? displayName;

  /// Getrimmter Anzeigename oder null.
  String? get normalizedDisplayName {
    final name = displayName?.trim();
    return name == null || name.isEmpty ? null : name;
  }
}

/// Gerade erstellter Link. Die Adresse zeigt Gainer nur jetzt; der Server
/// speichert sie nicht.
@immutable
class CreatedShareLink {
  const CreatedShareLink({
    required this.id,
    required this.url,
    required this.title,
    this.expiresAt,
  });

  final String id;

  /// Server-Adresse der App plus `path` der Antwort.
  final Uri url;
  final String title;

  /// Null gilt, bis der Nutzer den Link beendet.
  final DateTime? expiresAt;
}

/// Aktiver Link in der Verwaltung, ohne Adresse.
@immutable
class ShareLinkSummary {
  const ShareLinkSummary({
    required this.id,
    required this.target,
    required this.title,
    required this.contents,
    required this.createdAt,
    this.displayName,
    this.expiresAt,
  });

  final String id;
  final ShareLinkTarget target;
  final String title;
  final ShareLinkContents contents;
  final DateTime createdAt;
  final String? displayName;

  /// Null gilt, bis der Nutzer den Link beendet.
  final DateTime? expiresAt;

  ShareLinkKind get kind => target.kind;
}

/// Warum Erstellen, Laden oder Beenden nicht geklappt hat.
enum ShareLinkFailure {
  /// Ohne Verbindung oder Netzfehler.
  offline,

  /// `share_link_not_found`: Training oder Tag (noch) nicht beim Server, Link
  /// schon beendet.
  notFound,

  /// `share_link_day_empty`: Der Tag hat weder Training noch Eintrag, Wasser
  /// oder Aktivität; ein neuer Versuch hilft nicht.
  emptyDay,

  /// `share_link_period_empty`: Die Woche oder der Monat hat nichts zu
  /// teilen; ein neuer Versuch hilft nicht.
  emptyPeriod,

  /// `share_link_limit_reached`: 50 aktive Links.
  limitReached,

  /// 429: zu viele Links in kurzer Zeit.
  rateLimited,

  /// `share_link_invalid`.
  invalid,

  /// `share_link_too_large`.
  tooLarge,

  /// Alles andere.
  failed,
}

class ShareLinkException implements Exception {
  const ShareLinkException(this.failure);

  final ShareLinkFailure failure;

  @override
  String toString() => 'ShareLinkException(${failure.name})';
}
