import 'dart:convert';

/// Abschnitt der Release Notes, etwa „Neu und verbessert“.
class ReleaseNotesSection {
  const ReleaseNotesSection({required this.title, required this.items});

  final String title;
  final List<String> items;
}

/// Nutzerrelevante Release Notes, die der Release-Workflow in den Build packt
/// (`scripts/release_app_notes.py`). Builds ohne Release enthalten `{}`.
class ReleaseNotes {
  const ReleaseNotes({required this.version, required this.sections});

  final String version;
  final List<ReleaseNotesSection> sections;

  /// Liest das gebündelte JSON. Leeres oder ungültiges JSON, eine fehlende
  /// oder ungültige Version und leere Abschnitte ergeben null: Dann zeigt die
  /// App nichts.
  static ReleaseNotes? tryParse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;
    final version = decoded['version'];
    if (version is! String || parseReleaseVersion(version) == null) {
      return null;
    }
    final sections = _sections(decoded['sections']);
    if (sections.isEmpty) return null;
    return ReleaseNotes(version: version, sections: sections);
  }

  static List<ReleaseNotesSection> _sections(Object? raw) {
    if (raw is! List<Object?>) return const [];
    final sections = <ReleaseNotesSection>[];
    for (final entry in raw) {
      if (entry is! Map<String, Object?>) continue;
      final title = entry['title'];
      final items = entry['items'];
      if (title is! String || title.trim().isEmpty || items is! List<Object?>) {
        continue;
      }
      final texts = [
        for (final item in items)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      if (texts.isNotEmpty) {
        sections.add(ReleaseNotesSection(title: title.trim(), items: texts));
      }
    }
    return sections;
  }
}

/// `MAJOR.MINOR.PATCH` als Zahlen, sonst null.
List<int>? parseReleaseVersion(String value) {
  final match = RegExp(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$')
      .firstMatch(value);
  if (match == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
}

/// Vergleicht zwei Versionen numerisch. Eine unlesbare Version gilt als
/// älter als jede lesbare.
int compareReleaseVersions(String a, String b) {
  final left = parseReleaseVersion(a);
  final right = parseReleaseVersion(b);
  if (left == null || right == null) {
    return (left == null ? 0 : 1) - (right == null ? 0 : 1);
  }
  for (var i = 0; i < 3; i++) {
    final diff = left[i].compareTo(right[i]);
    if (diff != 0) return diff;
  }
  return 0;
}
