import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/release_notes/release_notes.dart';

void main() {
  group('ReleaseNotes.tryParse', () {
    test('reads version, sections and items', () {
      final notes = ReleaseNotes.tryParse(
        '{"version":"0.3.0","sections":[{"title":"Neu und verbessert",'
        '"items":["Heatmap.","  "]},{"title":"Fehlerbehebungen","items":[]}]}',
      );
      expect(notes?.version, '0.3.0');
      expect(notes?.sections.map((s) => s.title), ['Neu und verbessert']);
      expect(notes?.sections.single.items, ['Heatmap.']);
    });

    for (final source in [
      '',
      '{}',
      'nicht json',
      '[]',
      '{"version":"0.3","sections":[{"title":"A","items":["x"]}]}',
      '{"version":"0.3.0","sections":[]}',
      '{"version":"0.3.0","sections":[{"title":"A","items":[1]}]}',
      '{"sections":[{"title":"A","items":["x"]}]}',
    ]) {
      test('no notes for: $source', () {
        expect(ReleaseNotes.tryParse(source), isNull);
      });
    }
  });

  group('compareReleaseVersions', () {
    test('compares numerically', () {
      expect(compareReleaseVersions('0.10.0', '0.9.9'), greaterThan(0));
      expect(compareReleaseVersions('1.0.0', '1.0.0'), 0);
      expect(compareReleaseVersions('0.2.9', '0.3.0'), lessThan(0));
    });

    test('an unreadable version is older than any readable one', () {
      expect(compareReleaseVersions('kaputt', '0.0.1'), lessThan(0));
      expect(compareReleaseVersions('0.0.1', 'kaputt'), greaterThan(0));
      expect(compareReleaseVersions('kaputt', 'auch'), 0);
    });
  });
}
