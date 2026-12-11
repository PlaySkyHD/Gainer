import 'package:flutter/foundation.dart';

/// Art eines Teilen-Links: ein beendetes Training, ein Tag, eine
/// abgeschlossene Woche bzw. ein abgeschlossener Monat oder eine Cardio-Einheit
/// mit Strecke oder Distanz.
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
  month('month', 'Monat', 'Kalender, Volumen, Grundübungen, Ernährung'),

  /// Die Liste kennt die Einheit nicht und nennt Distanz, Tempo und Energie;
  /// das Sheet nennt, was die Einheit hat (`cardioShareContents`).
  cardio('cardio', 'Cardio', 'Distanz, Tempo, Energie');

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
  bool get hasNotes => this != week && this != month;

  /// Puls zeigen Training, Tag und Cardio, und nur mit Pulsdaten.
  bool get hasHeartRate => this != week && this != month;

  /// Eine Cardio-Seite zeigt kein Körpergewicht.
  bool get hasBodyWeight => this != cardio;

  /// Training und Tag nennen „Energie“ in [fixedContents]; ohne Körpergewicht
  /// fehlt dort geschätzte Energie (#930). Woche und Monat nennen keine.
  bool get namesUnitEnergy => this == workout || this == day;

  /// Schalter für den Mahlzeitenwert: „Mahlzeiten“ beim Tag, „Eiweißquellen“
  /// bei Woche und Monat, null bei Training und Cardio.
  String? get mealsLabel => switch (this) {
    workout || cardio => null,
    day => 'Mahlzeiten',
    week || month => 'Eiweißquellen',
  };

  /// Startwerte des Sheets: Puls ist bei Cardio aus (#844), bei Training und
  /// Tag an (#843).
  ShareLinkContents get defaultContents =>
      ShareLinkContents(heartRate: this != cardio);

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

/// Was ein Link geteilt hat: ein Training, ein Tag, eine Woche, ein Monat
/// oder eine Cardio-Einheit.
@immutable
class ShareLinkTarget {
  const ShareLinkTarget.workout(String this.workoutId)
    : kind = ShareLinkKind.workout,
      localDate = null,
      cardioSessionId = null;

  /// [localDate] im Format `yyyy-MM-dd`.
  const ShareLinkTarget.day(String this.localDate)
    : kind = ShareLinkKind.day,
      workoutId = null,
      cardioSessionId = null;

  /// Eine abgeschlossene Woche ab ihrem Montag ([monday] `yyyy-MM-dd`).
  const ShareLinkTarget.week(String monday)
    : kind = ShareLinkKind.week,
      workoutId = null,
      localDate = monday,
      cardioSessionId = null;

  /// Ein abgeschlossener Monat ab seinem Ersten ([first] `yyyy-MM-dd`).
  const ShareLinkTarget.month(String first)
    : kind = ShareLinkKind.month,
      workoutId = null,
      localDate = first,
      cardioSessionId = null;

  /// Eine Cardio-Einheit mit Strecke oder Distanz.
  const ShareLinkTarget.cardio(String this.cardioSessionId)
    : kind = ShareLinkKind.cardio,
      workoutId = null,
      localDate = null;

  const ShareLinkTarget._(
    this.kind,
    this.workoutId,
    this.localDate,
    this.cardioSessionId,
  );

  /// Aus Listeneinträgen des Servers; die Art bestimmt, welcher Bezug zählt.
  factory ShareLinkTarget.of(
    ShareLinkKind kind, {
    String? workoutId,
    String? localDate,
    String? cardioSessionId,
  }) => ShareLinkTarget._(kind, workoutId, localDate, cardioSessionId);

  final ShareLinkKind kind;
  final String? workoutId;
  final String? localDate;
  final String? cardioSessionId;
}

/// Ein- und ausblendbare Inhalte. Standard: Notizen und Körpergewicht aus,
/// Mahlzeiten und Puls an; bei Cardio Puls aus
/// ([ShareLinkKind.defaultContents]).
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

  /// Puls der geteilten Trainings (Training und Tag) bzw. der Cardio-Einheit.
  /// Wirkt nur mit Pulsdaten; in der Liste steht der wirksame Wert.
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
    if (bodyWeight && kind.hasBodyWeight) 'Körpergewicht',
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

  /// `share_link_not_found`: Training, Tag oder Cardio-Einheit bzw. ihre
  /// Strecke (noch) nicht beim Server, Link schon beendet.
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
