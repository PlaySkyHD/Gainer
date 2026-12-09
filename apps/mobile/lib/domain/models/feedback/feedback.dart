/// Feedback an den Betrieb (Fehler, Wunsch, Frage) samt den reinen Regeln
/// für die Sichtung durch Admins: Erkennung von Zahlen mit Einheit und der
/// vorausgefüllte GitHub-Link ohne persönliche Angaben.
library;

/// Höchstlänge der Beschreibung in UTF-16-Einheiten, wie auf dem Server
/// (`String.length`); ein Emoji zählt dort meist als zwei.
const feedbackMaxLength = 2000;

/// Feste Bereiche für „Bereich (optional)“; gesendet wird die Beschriftung.
const feedbackAreas = [
  'Übersicht',
  'Training',
  'Ernährung',
  'Körper',
  'Mehr/Einstellungen',
  'Apple Watch',
  'Widget',
  'Verbundene KI-App',
  'Sonstiges',
];

enum FeedbackCategory {
  bug('bug', 'Fehler', 'bug'),
  wish('wish', 'Wunsch', 'enhancement'),
  question('question', 'Frage', 'question');

  const FeedbackCategory(this.wire, this.label, this.gitHubLabel);

  /// Wert im API-Vertrag.
  final String wire;

  /// Deutsche Beschriftung in der App.
  final String label;

  /// Label des GitHub-Issues.
  final String gitHubLabel;

  static FeedbackCategory? fromWire(Object? value) {
    for (final category in values) {
      if (category.wire == value) return category;
    }
    return null;
  }
}

enum FeedbackSource {
  app('app', 'App'),
  mcp('mcp', 'Verbundene App');

  const FeedbackSource(this.wire, this.label);

  final String wire;
  final String label;

  static FeedbackSource? fromWire(Object? value) {
    for (final source in values) {
      if (source.wire == value) return source;
    }
    return null;
  }
}

enum FeedbackStatus {
  newEntry('new', 'Neu'),
  seen('seen', 'Angeschaut'),
  adopted('adopted', 'Übernommen'),
  discarded('discarded', 'Verworfen');

  const FeedbackStatus(this.wire, this.label);

  final String wire;
  final String label;

  /// Nur neue und angeschaute Einträge lassen sich übernehmen oder verwerfen.
  bool get isOpen => this == newEntry || this == seen;

  static FeedbackStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wire == value) return status;
    }
    return null;
  }
}

/// Filter der Admin-Liste; „Erledigt“ umfasst übernommen und verworfen.
enum FeedbackListFilter {
  newEntries('new', 'Neu'),
  seen('seen', 'Angeschaut'),
  done('done', 'Erledigt');

  const FeedbackListFilter(this.wire, this.label);

  final String wire;
  final String label;
}

/// Zahl mit Einheit (`82 kg`, `2400 kcal`, `12,5 %`) im Text als Bereich
/// `[start, end)` in UTF-16-Einheiten.
typedef UnitValueRange = ({int start, int end});

/// Zahl (auch mit Dezimalkomma, -punkt oder Tausenderpunkt) direkt oder mit
/// einem Leerzeichen gefolgt von einer Einheit. Die Zahl beginnt nicht mitten
/// in einem Wort oder einer anderen Zahl, die Einheit endet an einer
/// Wortgrenze: „5 kgx“ oder „Training“ zählen nicht.
final _unitValue = RegExp(
  r'(?<![\p{L}\p{N}_.,])\d+(?:[.,]\d+)*[  ]?'
  r'(?:(?:kcal|kj|kg|lbs|lb|bpm|ml|g|l)(?![\p{L}\p{N}_])|%)',
  caseSensitive: false,
  unicode: true,
);

/// Findet Zahlen mit Einheit (kg, g, kcal, kJ, lb, lbs, bpm, ml, l, %), damit
/// Admins Gesundheitswerte vor einer Übernahme nach GitHub entfernen.
List<UnitValueRange> findUnitValues(String text) => [
  for (final match in _unitValue.allMatches(text))
    (start: match.start, end: match.end),
];

const _gitHubNewIssue = 'https://github.com/PlaySkyHD/Gainer/issues/new';

/// Höchstlänge der kodierten URL; längere Texte werden gekürzt.
const gitHubIssueUrlMaxLength = 8000;
const _truncatedMarker = '…(gekürzt)';
const _titleLength = 60;

/// Baut den vorausgefüllten Link für ein neues GitHub-Issue. Er enthält nur
/// Art, Bereich, Quelle, Client und Text, nie E-Mail, Konto, Feedback-Id oder
/// Eingangszeit. Ist die kodierte URL länger als
/// [gitHubIssueUrlMaxLength], wird der Text gekürzt und markiert.
Uri buildGitHubIssueUrl({
  required FeedbackCategory category,
  required FeedbackSource source,
  required String text,
  String? area,
  String? client,
}) {
  final trimmed = text.trim();
  final title = '[Feedback] ${_titleOf(trimmed)}';
  String url(String body) => _issueUrl(
    title: title,
    body: _bodyOf(category, area, source, client, body),
    label: category.gitHubLabel,
  );

  final full = url(trimmed);
  if (full.length <= gitHubIssueUrlMaxLength) return Uri.parse(full);

  final characters = trimmed.runes.toList();
  var low = 0;
  var high = characters.length;
  while (low < high) {
    final middle = (low + high + 1) ~/ 2;
    if (url(_shortened(characters, middle)).length <= gitHubIssueUrlMaxLength) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  return Uri.parse(url(_shortened(characters, low)));
}

String _shortened(List<int> runes, int length) =>
    '${String.fromCharCodes(runes.take(length)).trimRight()}$_truncatedMarker';

String _titleOf(String text) {
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ');
  final runes = singleLine.runes;
  if (runes.length <= _titleLength) return singleLine;
  return String.fromCharCodes(runes.take(_titleLength)).trimRight();
}

String _bodyOf(
  FeedbackCategory category,
  String? area,
  FeedbackSource source,
  String? client,
  String text,
) {
  final origin = [
    source.label,
    if (client != null && client.trim().isNotEmpty) client.trim(),
  ].join(' · ');
  final areaLabel = area == null || area.trim().isEmpty ? '–' : area.trim();
  return [
    '**Kategorie:** ${category.label}',
    '**Bereich:** $areaLabel',
    '**Quelle/Client:** $origin',
    '',
    text,
    '',
    '---',
    'Aus Gainer-Feedback übernommen',
  ].join('\n');
}

String _issueUrl({
  required String title,
  required String body,
  required String label,
}) =>
    '$_gitHubNewIssue'
    '?title=${Uri.encodeComponent(title)}'
    '&body=${Uri.encodeComponent(body)}'
    '&labels=${Uri.encodeComponent(label)}';
