import '../../../domain/models/sharing/share_link.dart';

/// Body von `POST /api/v1/share-links`. Training und Cardio senden immer
/// `includeMeals: false`, weil sie keine Mahlzeiten haben, Cardio
/// `includeBodyWeight: false`, Woche und Monat `includeNotes: false` und
/// `includeHeartRate: false`, weil ihre Seiten weder Notizen noch Puls zeigen.
/// `includeHeartRate` geht immer mit: Fehlt es, gilt Puls beim Server als
/// aus.
class ApiShareLinkRequest {
  const ApiShareLinkRequest(this.draft);

  final ShareLinkDraft draft;

  Map<String, Object?> toJson() {
    final target = draft.target;
    final kind = target.kind;
    final isWorkout = kind == ShareLinkKind.workout;
    final isCardio = kind == ShareLinkKind.cardio;
    return {
      'kind': kind.wire,
      'workoutId': isWorkout ? target.workoutId : null,
      'localDate': isWorkout || isCardio ? null : target.localDate,
      // Nur bei Cardio, damit Training, Tag, Woche und Monat wie bisher senden.
      if (isCardio) 'cardioSessionId': target.cardioSessionId,
      'expiresInDays': draft.expiry.days,
      'includeNotes': kind.hasNotes && draft.contents.notes,
      'includeBodyWeight': kind.hasBodyWeight && draft.contents.bodyWeight,
      'includeMeals': kind.mealsLabel != null && draft.contents.meals,
      'includeHeartRate': kind.hasHeartRate && draft.contents.heartRate,
      'displayName': draft.normalizedDisplayName,
    };
  }
}

/// Antwort 201 auf das Erstellen. [path] ist `/s/` plus 22 Zeichen; die
/// Adresse entsteht nur aus der Server-Adresse der App und diesem Pfad.
class ApiCreatedShareLink {
  const ApiCreatedShareLink({
    required this.id,
    required this.path,
    required this.title,
    this.expiresAt,
  });

  final String id;
  final String path;
  final String title;
  final DateTime? expiresAt;

  /// Nur `/s/` mit 22 Zeichen Base64Url; alles andere (fremder Host, `//`,
  /// Abfrage) lehnt die App ab.
  static final pathPattern = RegExp(r'^/s/[A-Za-z0-9_-]{22}$');

  factory ApiCreatedShareLink.fromJson(Map<String, dynamic> json) {
    final path = json['path'];
    if (path is! String || !pathPattern.hasMatch(path)) {
      throw const FormatException('Invalid share link path.');
    }
    return ApiCreatedShareLink(
      id: _string(json, 'id'),
      path: path,
      title: _string(json, 'title'),
      expiresAt: _optionalDate(json, 'expiresAt'),
    );
  }
}

/// Antwort von `GET /api/v1/share-links`: aktive Links, neueste zuerst.
class ApiShareLinkList {
  const ApiShareLinkList(this.items);

  final List<ShareLinkSummary> items;

  factory ApiShareLinkList.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    if (items is! List || items.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('Invalid share link list response.');
    }
    return ApiShareLinkList([
      for (final item in items.cast<Map<String, dynamic>>()) _summary(item),
    ]);
  }

  static ShareLinkSummary _summary(Map<String, dynamic> json) {
    final kind = ShareLinkKind.fromWire(json['kind']);
    if (kind == null) {
      throw const FormatException('Invalid share link kind.');
    }
    return ShareLinkSummary(
      id: _string(json, 'id'),
      target: ShareLinkTarget.of(
        kind,
        workoutId: _optionalString(json, 'workoutId'),
        localDate: _optionalString(json, 'localDate'),
        cardioSessionId: _optionalString(json, 'cardioSessionId'),
      ),
      title: _string(json, 'title'),
      contents: ShareLinkContents(
        notes: _bool(json, 'includeNotes'),
        bodyWeight: _bool(json, 'includeBodyWeight'),
        meals: _bool(json, 'includeMeals'),
        // Ältere Server kennen das Feld nicht; ihre Seiten zeigen keinen Puls.
        heartRate: _optionalBool(json, 'includeHeartRate') ?? false,
      ),
      displayName: _optionalString(json, 'displayName'),
      createdAt: _date(json, 'createdAt'),
      expiresAt: _optionalDate(json, 'expiresAt'),
    );
  }
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Invalid share link field "$key".');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Invalid share link field "$key".');
  }
  return value;
}

bool _bool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw FormatException('Invalid share link field "$key".');
  }
  return value;
}

bool? _optionalBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! bool) {
    throw FormatException('Invalid share link field "$key".');
  }
  return value;
}

DateTime _date(Map<String, dynamic> json, String key) {
  final value = DateTime.tryParse(_string(json, key));
  if (value == null) {
    throw FormatException('Invalid share link field "$key".');
  }
  return value.toUtc();
}

DateTime? _optionalDate(Map<String, dynamic> json, String key) =>
    json[key] == null ? null : _date(json, key);
