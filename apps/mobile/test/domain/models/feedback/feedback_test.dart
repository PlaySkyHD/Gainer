import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/feedback/feedback.dart';

List<String> _matches(String text) => [
  for (final range in findUnitValues(text))
    text.substring(range.start, range.end),
];

void main() {
  group('findUnitValues', () {
    test('finds numbers with units, with or without a space', () {
      expect(_matches('Nach 82 kg und 2400 kcal stürzt die App ab'), [
        '82 kg',
        '2400 kcal',
      ]);
      expect(_matches('82kg, 150g, 500 ml, 1 l, 30 %, 12%'), [
        '82kg',
        '150g',
        '500 ml',
        '1 l',
        '30 %',
        '12%',
      ]);
      expect(_matches('180 lb oder 180 lbs, Puls 140 bpm, 900 kJ'), [
        '180 lb',
        '180 lbs',
        '140 bpm',
        '900 kJ',
      ]);
    });

    test('is case-insensitive and accepts decimal comma and point', () {
      expect(_matches('82,5 KG und 2.400 KCAL und 0.5 L'), [
        '82,5 KG',
        '2.400 KCAL',
        '0.5 L',
      ]);
    });

    test('respects word boundaries', () {
      expect(_matches('Training'), isEmpty);
      expect(_matches('5 kgx'), isEmpty);
      expect(_matches('10 gramm, 3 lbx, 2 bpms'), isEmpty);
      expect(_matches('Satz 3 von 5'), isEmpty);
      expect(_matches('abc12 kg'), isEmpty);
    });

    test('returns nothing for text without units', () {
      expect(findUnitValues('Die App stürzt beim Öffnen ab.'), isEmpty);
    });
  });

  group('buildGitHubIssueUrl', () {
    test('prefills title, body and label without personal data', () {
      final uri = buildGitHubIssueUrl(
        category: FeedbackCategory.wish,
        source: FeedbackSource.app,
        client: '1.4.0 (212)',
        area: 'Training',
        text: 'Bitte eine Pause-Taste in der Live Activity.',
      );

      expect(uri.scheme, 'https');
      expect(uri.host, 'github.com');
      expect(uri.path, '/PlaySkyHD/Gainer/issues/new');
      expect(uri.queryParameters.keys, ['title', 'body', 'labels']);
      expect(
        uri.queryParameters['title'],
        '[Feedback] Bitte eine Pause-Taste in der Live Activity.',
      );
      expect(uri.queryParameters['labels'], 'enhancement');
      final body = uri.queryParameters['body']!;
      expect(body, contains('Wunsch'));
      expect(body, contains('Training'));
      expect(body, contains('App · 1.4.0 (212)'));
      expect(body, contains('Bitte eine Pause-Taste in der Live Activity.'));
      expect(body, contains('Aus Gainer-Feedback übernommen'));
      expect(body, isNot(contains('@')));
      expect(uri.toString(), isNot(contains('%20%2B')));
    });

    test('maps categories to labels', () {
      String label(FeedbackCategory category) => buildGitHubIssueUrl(
        category: category,
        source: FeedbackSource.mcp,
        text: 'Text',
      ).queryParameters['labels']!;

      expect(label(FeedbackCategory.bug), 'bug');
      expect(label(FeedbackCategory.wish), 'enhancement');
      expect(label(FeedbackCategory.question), 'question');
    });

    test('takes the first 60 characters of the text as title', () {
      final text = 'a' * 59 + 'bcdef';
      final uri = buildGitHubIssueUrl(
        category: FeedbackCategory.bug,
        source: FeedbackSource.app,
        text: text,
      );

      expect(uri.queryParameters['title'], '[Feedback] ${'a' * 59}b');
    });

    test('shortens a long text so the URL stays within 8000 characters', () {
      final text = List.filled(3000, 'ä ö').join(' ');
      final uri = buildGitHubIssueUrl(
        category: FeedbackCategory.bug,
        source: FeedbackSource.app,
        text: text,
      );

      expect(uri.toString().length, lessThanOrEqualTo(8000));
      expect(uri.toString().length, greaterThan(7900));
      final body = uri.queryParameters['body']!;
      expect(body, contains('…(gekürzt)'));
      expect(body, contains('Aus Gainer-Feedback übernommen'));
    });

    test('keeps a short text unchanged', () {
      final uri = buildGitHubIssueUrl(
        category: FeedbackCategory.question,
        source: FeedbackSource.mcp,
        client: 'Claude',
        text: 'Wie exportiere ich?',
      );

      expect(uri.queryParameters['body'], isNot(contains('gekürzt')));
      expect(uri.queryParameters['body'], contains('Verbundene App · Claude'));
    });
  });
}
