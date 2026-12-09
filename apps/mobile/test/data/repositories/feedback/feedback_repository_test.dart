import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/feedback_api_models.dart';
import 'package:gainer_mobile/data/repositories/feedback/feedback_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/feedback/feedback.dart';

void main() {
  test('sends trimmed text, area and app version', () async {
    final api = _FakeApi();
    final repository = ApiFeedbackRepository(
      api: api,
      online: true,
      appVersion: _Version('1.4.0 (212)'),
    );

    final result = await repository.submit(
      category: FeedbackCategory.bug,
      area: 'Training',
      text: '  Absturz beim Start \n',
    );

    expect(result, FeedbackSubmitResult.sent);
    expect(api.sent.single.toJson(), {
      'category': 'bug',
      'area': 'Training',
      'text': 'Absturz beim Start',
      'client': '1.4.0 (212)',
    });
  });

  test('sends without a version when the platform has none', () async {
    final api = _FakeApi();
    final repository = ApiFeedbackRepository(
      api: api,
      online: true,
      appVersion: _Version(null),
    );

    await repository.submit(category: FeedbackCategory.wish, text: 'Idee');

    expect(api.sent.single.client, isNull);
  });

  test('maps failures to results', () async {
    Future<FeedbackSubmitResult> resultFor(ApiException error) =>
        ApiFeedbackRepository(
          api: _FakeApi(error: error),
          online: true,
          appVersion: _Version('1'),
        ).submit(category: FeedbackCategory.question, text: 'Frage');

    expect(
      await resultFor(
        const ApiException(
          statusCode: null,
          code: 'network_error',
          message: '',
        ),
      ),
      FeedbackSubmitResult.offline,
    );
    expect(
      await resultFor(
        const ApiException(
          statusCode: 429,
          code: 'feedback_rate_limited',
          message: '',
        ),
      ),
      FeedbackSubmitResult.rateLimited,
    );
    expect(
      await resultFor(
        const ApiException(
          statusCode: 400,
          code: 'feedback_invalid',
          message: '',
        ),
      ),
      FeedbackSubmitResult.invalid,
    );
    expect(
      await resultFor(
        const ApiException(statusCode: 500, code: 'server_error', message: ''),
      ),
      FeedbackSubmitResult.failed,
    );
  });

  test('offline accounts and blank text send nothing', () async {
    final api = _FakeApi();
    expect(
      await ApiFeedbackRepository(
        api: api,
        online: false,
        appVersion: _Version('1'),
      ).submit(category: FeedbackCategory.bug, text: 'Absturz'),
      FeedbackSubmitResult.offline,
    );
    expect(
      await ApiFeedbackRepository(
        api: api,
        online: true,
        appVersion: _Version('1'),
      ).submit(category: FeedbackCategory.bug, text: '   '),
      FeedbackSubmitResult.invalid,
    );
    expect(api.sent, isEmpty);
  });

  test('parses the admin list and detail', () {
    final list = ApiFeedbackList.fromJson({
      'newCount': 3,
      'items': [
        {
          'id': '10000000-0000-4000-8000-000000000001',
          'category': 'wish',
          'area': null,
          'source': 'mcp',
          'client': 'Claude',
          'createdAt': '2026-12-08T09:00:00Z',
          'status': 'new',
          'email': 'anna@example.test',
          'preview': 'Idee',
        },
      ],
    });
    expect(list.newCount, 3);
    expect(list.items.single.category, FeedbackCategory.wish);
    expect(list.items.single.source, FeedbackSource.mcp);
    expect(list.items.single.status, FeedbackStatus.newEntry);
    expect(list.items.single.area, isNull);

    final detail = ApiFeedbackDetail.fromJson({
      'id': '10000000-0000-4000-8000-000000000001',
      'category': 'bug',
      'area': 'Training',
      'source': 'app',
      'client': '1.4.0 (212)',
      'createdAt': '2026-12-08T09:00:00Z',
      'statusChangedAt': '2026-12-08T10:00:00Z',
      'status': 'adopted',
      'email': 'anna@example.test',
      'text': 'Volltext',
    });
    expect(detail.status, FeedbackStatus.adopted);
    expect(detail.status.isOpen, isFalse);
    expect(detail.text, 'Volltext');
    expect(
      () => ApiFeedbackDetail.fromJson({'id': 'x', 'category': 'other'}),
      throwsFormatException,
    );
  });
}

class _Version implements AppVersionPlatform {
  _Version(this.version);

  final String? version;

  @override
  Future<String> appVersion() async =>
      version ?? (throw StateError('no version'));
}

class _FakeApi extends ApiClient {
  _FakeApi({this.error})
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

  final ApiException? error;
  final sent = <ApiFeedbackSubmission>[];

  @override
  Future<void> submitFeedback(ApiFeedbackSubmission submission) async {
    if (error case final error?) throw error;
    sent.add(submission);
  }
}
