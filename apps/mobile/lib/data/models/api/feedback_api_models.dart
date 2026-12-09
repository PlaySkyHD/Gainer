import '../../../domain/models/feedback/feedback.dart';

/// Body von `POST /api/v1/feedback`.
class ApiFeedbackSubmission {
  const ApiFeedbackSubmission({
    required this.category,
    required this.text,
    this.area,
    this.client,
  });

  final FeedbackCategory category;
  final String text;
  final String? area;

  /// App-Version, z. B. „1.4.0 (212)“; null, wenn sie fehlt.
  final String? client;

  Map<String, Object?> toJson() => {
    'category': category.wire,
    'area': area,
    'text': text,
    'client': client,
  };
}

/// Zeile der Admin-Liste `GET /api/v1/account-operator/feedback`.
class ApiFeedbackSummary {
  const ApiFeedbackSummary({
    required this.id,
    required this.category,
    required this.source,
    required this.createdAt,
    required this.status,
    required this.email,
    required this.preview,
    this.area,
    this.client,
  });

  final String id;
  final FeedbackCategory category;
  final String? area;
  final FeedbackSource source;
  final String? client;
  final DateTime createdAt;
  final FeedbackStatus status;
  final String email;
  final String preview;

  factory ApiFeedbackSummary.fromJson(Map<String, dynamic> json) =>
      ApiFeedbackSummary(
        id: _string(json, 'id'),
        category: _category(json),
        area: _optionalString(json, 'area'),
        source: _source(json),
        client: _optionalString(json, 'client'),
        createdAt: _date(json, 'createdAt'),
        status: _status(json),
        email: _string(json, 'email'),
        preview: _string(json, 'preview'),
      );
}

/// Liste mit der Zahl neuer Einträge über alle Filter.
class ApiFeedbackList {
  const ApiFeedbackList({required this.newCount, required this.items});

  final int newCount;
  final List<ApiFeedbackSummary> items;

  factory ApiFeedbackList.fromJson(Map<String, dynamic> json) {
    final count = json['newCount'];
    final items = json['items'];
    if (count is! int || count < 0 || items is! List) {
      throw const FormatException('Invalid feedback list response.');
    }
    return ApiFeedbackList(
      newCount: count,
      items: [
        for (final item in items)
          if (item is Map<String, dynamic>)
            ApiFeedbackSummary.fromJson(item)
          else
            throw const FormatException('Invalid feedback list entry.'),
      ],
    );
  }
}

/// Detail `GET /api/v1/account-operator/feedback/{id}` mit vollem Text.
class ApiFeedbackDetail {
  const ApiFeedbackDetail({
    required this.id,
    required this.category,
    required this.source,
    required this.createdAt,
    required this.status,
    required this.email,
    required this.text,
    this.area,
    this.client,
    this.statusChangedAt,
  });

  final String id;
  final FeedbackCategory category;
  final String? area;
  final FeedbackSource source;
  final String? client;
  final DateTime createdAt;
  final DateTime? statusChangedAt;
  final FeedbackStatus status;
  final String email;
  final String text;

  ApiFeedbackDetail withStatus(FeedbackStatus status) => ApiFeedbackDetail(
    id: id,
    category: category,
    area: area,
    source: source,
    client: client,
    createdAt: createdAt,
    statusChangedAt: statusChangedAt,
    status: status,
    email: email,
    text: text,
  );

  factory ApiFeedbackDetail.fromJson(Map<String, dynamic> json) =>
      ApiFeedbackDetail(
        id: _string(json, 'id'),
        category: _category(json),
        area: _optionalString(json, 'area'),
        source: _source(json),
        client: _optionalString(json, 'client'),
        createdAt: _date(json, 'createdAt'),
        statusChangedAt: switch (json['statusChangedAt']) {
          final String value => DateTime.tryParse(value),
          _ => null,
        },
        status: _status(json),
        email: _string(json, 'email'),
        text: _string(json, 'text'),
      );
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid feedback field "$key".');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is String && value.trim().isNotEmpty ? value : null;
}

DateTime _date(Map<String, dynamic> json, String key) {
  final value = DateTime.tryParse(_string(json, key));
  if (value == null) throw FormatException('Invalid feedback field "$key".');
  return value;
}

FeedbackCategory _category(Map<String, dynamic> json) =>
    FeedbackCategory.fromWire(json['category']) ??
    (throw const FormatException('Invalid feedback category.'));

FeedbackSource _source(Map<String, dynamic> json) =>
    FeedbackSource.fromWire(json['source']) ??
    (throw const FormatException('Invalid feedback source.'));

FeedbackStatus _status(Map<String, dynamic> json) =>
    FeedbackStatus.fromWire(json['status']) ??
    (throw const FormatException('Invalid feedback status.'));
