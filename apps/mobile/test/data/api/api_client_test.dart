import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/models/api/strava_api_models.dart';
import 'package:gainer_mobile/data/models/api/sync_api_models.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/strava/strava_service.dart';
import 'package:gainer_mobile/data/repositories/training/muscle_suggestion_service.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/api/api_session_service.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/training/muscle_ai.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

void main() {
  group('ApiClient', () {
    test('loads server-computed progress insights', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        if (request.uri.path == '/api/v1/insights/dashboard') {
          return _json(request, {
            'asOfRevision': 12,
            'from': '2026-09-12',
            'through': '2026-10-12',
            'activeGoal': null,
            'latestWeight': {'date': '2026-10-10', 'weightKg': 75.5},
            'weightSeries': [
              {'date': '2026-10-10', 'weightKg': 75.5},
            ],
            'sevenDayWeight': {
              'averageAlgorithmVersion': 'a1',
              'trendAlgorithmVersion': 't1',
              'unit': 'kg',
              'from': '2026-10-05',
              'through': '2026-10-12',
              'expectedDays': 7,
              'observedDays': 1,
              'coverage': 0.14,
              'averageKg': 75.5,
              'trendKgPerWeek': null,
            },
            'weight': {
              'averageAlgorithmVersion': 'a1',
              'trendAlgorithmVersion': 't1',
              'unit': 'kg',
              'from': '2026-09-12',
              'through': '2026-10-12',
              'expectedDays': 30,
              'observedDays': 1,
              'coverage': 0.03,
              'averageKg': 75.5,
              'trendKgPerWeek': null,
            },
            'nutrition': {
              'algorithmVersion': 'n1',
              'expectedDays': 30,
              'observedDays': 1,
              'coverage': 0.03,
              'mealDiaryDays': 1,
              'legacyCheckInDays': 0,
              'caloriesKcal': {'value': 2100, 'observedDays': 1},
              'proteinGrams': {'value': 120, 'observedDays': 1},
              'carbohydrateGrams': {'value': null, 'observedDays': 0},
              'fatGrams': {'value': null, 'observedDays': 0},
            },
            'training': {
              'volumeAlgorithmVersion': 'v1',
              'estimatedOneRepMaxAlgorithmVersion': 'e1',
              'volumeUnit': 'kg-repetitions',
              'workoutCount': 2,
              'volumeKgRepetitions': 4200,
              'bestSet': null,
              'bodyweightMissing': false,
            },
            'workoutsLast7Days': 2,
          });
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        final dashboard = await api.getDashboardInsights(days: 30);
        expect(dashboard.training.workoutCount, 2);
        expect(dashboard.nutrition.caloriesKcal.value, 2100);
        // Server ohne Körperzusammensetzung: das Feld fehlt, nicht 0.
        expect(dashboard.bodyComposition, isNull);
        expect(requests, contains('GET /api/v1/insights/dashboard'));
      } finally {
        api.close();
        await server.close();
      }
    });

    test('uses the existing exercise and food catalog contracts', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add(
          '${request.method} ${request.uri.path}?${request.uri.query}',
        );
        if (request.uri.path == '/api/v1/exercises') {
          return _json(request, {
            'items': [
              {
                'id': 'exercise-1',
                'name': 'Squat',
                'description': null,
                'targetMuscle': 'Quadriceps',
                'muscleGroup': 'Legs',
                'equipment': 'Barbell',
                'isCustom': false,
                'catalogVersion': '2026.08.1',
                'version': 3,
                'exerciseType': 'strength',
                'notes': null,
                'bodyweightFactor': null,
                'weightFactor': null,
              },
            ],
            'offset': 0,
            'limit': 100,
            'total': 1,
          });
        }
        if (request.uri.path == '/api/v1/foods/search') {
          return _json(request, {'products': [], 'page': 2, 'hasMore': true});
        }
        if (request.uri.path == '/api/v1/foods/barcode/12345678') {
          return _json(request, {
            'barcode': '12345678',
            'productName': 'Oats',
            'brand': null,
            'basisGrams': 100,
            'kilocaloriesPer100Grams': 372,
            'proteinGramsPer100Grams': 13,
            'carbohydrateGramsPer100Grams': 58,
            'fatGramsPer100Grams': 7,
            'qualityIndicators': [],
            'retrievedAtUtc': '2026-10-12T10:00:00Z',
            'isStale': false,
            'source': 'catalog',
          });
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        final exercises = await api.getExercises(targetMuscle: 'Quadriceps');
        final foods = await api.searchFoods(query: 'oats', page: 2);
        final food = await api.lookupFoodByBarcode('12345678');
        expect(exercises.items.single.catalogVersion, '2026.08.1');
        expect(exercises.items.single.version, 3);
        expect(foods.page, 2);
        expect(foods.hasMore, isTrue);
        expect(food.productName, 'Oats');
        expect(
          requests,
          contains(
            'GET /api/v1/exercises?offset=0&limit=100&targetMuscle=Quadriceps',
          ),
        );
        expect(
          requests,
          contains('GET /api/v1/foods/search?query=oats&page=2&pageSize=10'),
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'asks for muscle suggestions and parses question and suggestion',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final server = await _TestApiServer.start((request) async {
          if (request.uri.path == '/api/v1/exercises/muscle-suggestions') {
            final body = jsonDecode(
              await utf8.decoder.bind(request).join(),
            ) as Map<String, dynamic>;
            bodies.add(body);
            return _json(
              request,
              (body['turns'] as List).isEmpty
                  ? {
                      'kind': 'question',
                      'question': 'Welcher Griff?',
                      'options': ['Eng', 'Weit'],
                      'primaryMuscles': [],
                      'secondaryMuscles': [],
                      'explanation': null,
                    }
                  : {
                      'kind': 'suggestion',
                      'question': null,
                      'options': [],
                      'primaryMuscles': ['lats', 'futureMuscle'],
                      'secondaryMuscles': ['biceps'],
                      'explanation': 'Latissimus.',
                    },
            );
          }
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          final service = ApiMuscleSuggestionService(api);
          final question = await service.suggest(
            name: 'Rudern',
            kind: ExerciseKind.strength,
          );
          final suggestion = await service.suggest(
            name: 'Rudern',
            kind: ExerciseKind.strength,
            turns: const [
              MuscleAiTurn(question: 'Welcher Griff?', answer: 'Eng'),
            ],
          );

          expect((question as MuscleAiQuestion).options, ['Eng', 'Weit']);
          expect((suggestion as MuscleAiSuggestion).primary, [Muscle.lats]);
          expect(suggestion.secondary, [Muscle.biceps]);
          expect(suggestion.hasUnknownMuscles, isTrue);
          expect(bodies.first['exerciseType'], 'strength');
          expect(bodies.last['turns'], [
            {'question': 'Welcher Griff?', 'answer': 'Eng'},
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test('a suggestion with only unknown muscles is no format error', () async {
      final server = await _TestApiServer.start((request) async {
        if (request.uri.path == '/api/v1/exercises/muscle-suggestions') {
          await utf8.decoder.bind(request).join();
          return _json(request, {
            'kind': 'suggestion',
            'question': null,
            'options': [],
            'primaryMuscles': ['futureMuscle'],
            'secondaryMuscles': ['otherFutureMuscle'],
            'explanation': 'Neu.',
          });
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        final reply = await ApiMuscleSuggestionService(api)
            .suggest(name: 'Neue Übung', kind: ExerciseKind.strength);

        final suggestion = reply as MuscleAiSuggestion;
        expect(suggestion.hasNoKnownMuscles, isTrue);
        expect(suggestion.hasUnknownMuscles, isTrue);
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'uploads nutrition estimate and label scan as consented multipart drafts',
      () async {
        final uploadPaths = <String>[];
        final server = await _TestApiServer.start((request) async {
          if (request.uri.path.endsWith('/meal-estimates') ||
              request.uri.path.endsWith('/label-scans')) {
            final contentType = request.headers.contentType;
            expect(contentType?.mimeType, 'multipart/form-data');
            expect(contentType?.parameters['boundary'], isNotEmpty);
            final body = await utf8.decoder.bind(request).join();
            expect(body, contains('image/jpeg'));
            uploadPaths.add(request.uri.path);
            if (request.uri.path.endsWith('/meal-estimates')) {
              expect(body, contains('name="imageConsent"'));
              expect(body, contains('true'));
              return _json(request, {
                'components': [],
                'provider': 'estimate-provider',
                'schemaVersion': '1',
                'estimatedAtUtc': '2026-10-12T10:00:00Z',
              });
            }
            return _json(request, {
              'basis': 'Per100Grams',
              'servingMassGrams': null,
              'kilocalories': {
                'originalValue': 100,
                'per100Grams': 100,
                'status': 'Confirmed',
                'evidence': null,
              },
              'proteinGrams': {
                'originalValue': 5,
                'per100Grams': 5,
                'status': 'Confirmed',
                'evidence': null,
              },
              'carbohydrateGrams': {
                'originalValue': 20,
                'per100Grams': 20,
                'status': 'Confirmed',
                'evidence': null,
              },
              'fatGrams': {
                'originalValue': 2,
                'per100Grams': 2,
                'status': 'Confirmed',
                'evidence': null,
              },
              'canConfirm': true,
              'provider': 'scanner',
              'providerModelVersion': 'model-1',
              'parserVersion': 'parser-1',
              'scannedAtUtc': '2026-10-12T10:00:00Z',
            });
          }
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          final bytes = Uint8List.fromList([1, 2, 3]);
          final estimate = await api.estimateMeal(
            text: 'Oats',
            imageBytes: bytes,
            imageContentType: 'image/jpeg',
            imageConsent: true,
          );
          final scan = await api.scanNutritionLabel(
            imageBytes: bytes,
            imageContentType: 'image/jpeg',
          );
          expect(estimate.provider, 'estimate-provider');
          expect(scan.canConfirm, isTrue);
          expect(uploadPaths, [
            '/api/v1/nutrition/meal-estimates',
            '/api/v1/nutrition/label-scans',
          ]);
          await expectLater(
            api.estimateMeal(imageBytes: bytes, imageContentType: 'image/jpeg'),
            throwsArgumentError,
          );
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test('runs login, restore by refresh, protected mutation, and logout with bearer tokens', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        expect(request.headers.value('origin'), isNull);
        expect(request.headers.value('cookie'), isNull);
        expect(request.headers.value('x-csrf-token'), isNull);

        if (request.uri.path == '/api/v1/auth/login') {
          expect(request.headers.value('authorization'), isNull);
          final body = jsonDecode(
            await utf8.decoder.bind(request).join(),
          ) as Map<String, dynamic>;
          expect(body, {
            'email': 'member@example.test',
            'password': 'secret-never-store',
            'deviceName': 'Gainer iPhone',
          });
          return _json(request, _tokens(1));
        }

        if (request.uri.path == '/api/v1/auth/refresh') {
          expect(request.headers.value('authorization'), isNull);
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'refreshToken': 'refresh-1',
          });
          return _json(request, _tokens(2));
        }

        if (request.uri.path == '/api/v1/auth/session') {
          final authorization = request.headers.value('authorization');
          expect(authorization, anyOf('Bearer access-1', 'Bearer access-2'));
          return _json(request, {
            'userId': '11111111-1111-4111-8111-111111111111',
            'email': 'member@example.test',
            'isAccountOperator': false,
          });
        }

        if (request.uri.path.endsWith('/status') && request.method == 'PUT') {
          expect(request.headers.value('authorization'), 'Bearer access-2');
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'isActive': false,
          });
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }

        if (request.uri.path == '/api/v1/auth/logout') {
          expect(request.headers.value('authorization'), 'Bearer access-2');
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }

        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final secureStorage = _MemorySecureSession();
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      final sessions = ApiSessionService(
        api: api,
        secureStorage: secureStorage,
      );

      try {
        final signedIn = await sessions.login(
          'member@example.test',
          'secret-never-store',
        );
        expect(signedIn.email, 'member@example.test');
        final checkpointText = utf8.decode(secureStorage.checkpoint!);
        expect(checkpointText, contains('"schemaVersion":2'));
        expect(checkpointText, contains('refresh-1'));
        expect(checkpointText, isNot(contains('secret-never-store')));
        expect(checkpointText, isNot(contains('access-1')));

        // A restart keeps only the refresh token; the first request renews.
        api.clearTokens();
        final restored = await sessions.restore();
        expect(restored?.userId, signedIn.userId);
        final rotatedText = utf8.decode(secureStorage.checkpoint!);
        expect(rotatedText, contains('refresh-2'));
        expect(rotatedText, isNot(contains('refresh-1')));

        await api.setAccountStatus(
          '22222222-2222-4222-8222-222222222222',
          false,
        );
        await sessions.logout();

        expect(secureStorage.checkpoint, isNull);
        expect(api.hasDeviceSession, isFalse);
        expect(requests, [
          'POST /api/v1/auth/login',
          'GET /api/v1/auth/session',
          'POST /api/v1/auth/refresh',
          'GET /api/v1/auth/session',
          'PUT /api/v1/account-operator/accounts/22222222-2222-4222-8222-222222222222/status',
          'POST /api/v1/auth/logout',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test('accepting an invitation signs in like a login; an older server answers 204', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        if (request.uri.path == '/api/v1/auth/invitations/accept') {
          expect(request.headers.value('authorization'), isNull);
          final body = jsonDecode(
            await utf8.decoder.bind(request).join(),
          ) as Map<String, dynamic>;
          expect(body, {
            'token': body['token'],
            'password': 'first-password',
            'startSession': true,
            'deviceName': 'Gainer iPhone',
          });
          if (body['token'] == 'current-server') {
            return _json(request, _tokens(1));
          }
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }

        if (request.uri.path == '/api/v1/auth/session') {
          expect(request.headers.value('authorization'), 'Bearer access-1');
          return _json(request, {
            'userId': '33333333-3333-4333-8333-333333333333',
            'email': 'invited@example.test',
            'isAccountOperator': false,
          });
        }

        if (request.uri.path.endsWith('/role') && request.method == 'PUT') {
          expect(request.headers.value('authorization'), 'Bearer access-1');
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'isAccountOperator': true,
          });
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }

        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final secureStorage = _MemorySecureSession();
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      final sessions = ApiSessionService(
        api: api,
        secureStorage: secureStorage,
      );

      try {
        final older = await sessions.acceptInvitation(
          'older-server',
          'first-password',
        );
        expect(older, isNull);
        expect(api.hasDeviceSession, isFalse);
        expect(secureStorage.checkpoint, isNull);

        final session = await sessions.acceptInvitation(
          'current-server',
          'first-password',
        );
        expect(session?.email, 'invited@example.test');
        expect(api.hasDeviceSession, isTrue);
        final checkpointText = utf8.decode(secureStorage.checkpoint!);
        expect(checkpointText, contains('refresh-1'));
        expect(checkpointText, isNot(contains('first-password')));

        await api.setAccountRole('22222222-2222-4222-8222-222222222222', true);
        expect(requests, [
          'POST /api/v1/auth/invitations/accept',
          'POST /api/v1/auth/invitations/accept',
          'GET /api/v1/auth/session',
          'PUT /api/v1/account-operator/accounts/22222222-2222-4222-8222-222222222222/role',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test('a rejected invitation keeps status and stable code, even without a problem body', () async {
      final server = await _TestApiServer.start((request) async {
        final body = jsonDecode(
          await utf8.decoder.bind(request).join(),
        ) as Map<String, dynamic>;
        if (body['password'] == 'abcdef') {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType('application', 'problem+json')
            ..write(
              jsonEncode({
                'title': 'Server-Text',
                'status': 400,
                'code': 'password_invalid',
              }),
            );
          return request.response.close();
        }
        // Wie ein vorgeschalteter Proxy: 429 ohne auswertbaren Body.
        request.response
          ..statusCode = HttpStatus.tooManyRequests
          ..headers.contentType = ContentType.html
          ..write('<html>Too Many Requests</html>');
        return request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

      try {
        await expectLater(
          api.acceptInvitation(
            const ApiAcceptInvitationRequest(token: 't', password: 'abcdef'),
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having((e) => e.code, 'code', 'password_invalid'),
          ),
        );
        await expectLater(
          api.acceptInvitation(
            const ApiAcceptInvitationRequest(token: 't', password: 'Abc1!x'),
          ),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 429),
          ),
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test('passkey sign-in stores the device session and a cancelled sheet sends nothing', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        expect(
          request.headers.value('authorization'),
          anyOf(isNull, 'Bearer access-1'),
        );
        if (request.uri.path == '/api/v1/auth/passkeys/request-options') {
          return _json(request, {
            'optionsJson': jsonEncode({
              'challenge': 'AQID',
              'rpId': 'gainer.markfort.xyz',
            }),
            'state': 'opaque-state',
          });
        }
        if (request.uri.path == '/api/v1/auth/passkeys/login') {
          final body = jsonDecode(
            await utf8.decoder.bind(request).join(),
          ) as Map<String, dynamic>;
          expect(body['state'], 'opaque-state');
          expect(body['deviceName'], 'Gainer iPhone');
          final credential = jsonDecode(
            body['credentialJson'] as String,
          ) as Map<String, dynamic>;
          expect(credential['type'], 'public-key');
          expect(
            (credential['response'] as Map<String, dynamic>)['signature'],
            'BA',
          );
          return _json(request, _tokens(1));
        }
        if (request.uri.path == '/api/v1/auth/session') {
          return _json(request, {
            'userId': '11111111-1111-4111-8111-111111111111',
            'email': 'member@example.test',
            'isAccountOperator': false,
          });
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final secureStorage = _MemorySecureSession();
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      final sessions = ApiSessionService(
        api: api,
        secureStorage: secureStorage,
      );
      final passkeys = _ScriptedPasskeys();
      try {
        passkeys.cancel = true;
        expect(await sessions.loginWithPasskey(passkeys), isNull);
        expect(requests, ['POST /api/v1/auth/passkeys/request-options']);
        expect(secureStorage.checkpoint, isNull);

        passkeys.cancel = false;
        final session = await sessions.loginWithPasskey(passkeys);
        expect(session?.email, 'member@example.test');
        expect(passkeys.challenges.single, [1, 2, 3]);
        expect(utf8.decode(secureStorage.checkpoint!), contains('refresh-1'));
        expect(requests.skip(1), [
          'POST /api/v1/auth/passkeys/request-options',
          'POST /api/v1/auth/passkeys/login',
          'GET /api/v1/auth/session',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test('lists and disconnects connected assistants', () async {
      const id = '0b6a1c4e-2f3d-4a5b-8c7d-9e0f1a2b3c4d';
      final requests = <String>[];
      var invalidList = false;
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        if (request.uri.path == '/api/v1/auth/login') {
          return _json(request, _tokens(1));
        }
        expect(request.headers.value('authorization'), 'Bearer access-1');
        if (request.uri.path == '/api/v1/auth/connectors' && invalidList) {
          return _json(request, {'not': 'a list'});
        }
        if (request.uri.path == '/api/v1/auth/connectors') {
          return _jsonList(request, [
            {
              'id': id,
              'name': 'ChatGPT',
              'createdAt': '2026-11-27T10:00:00+00:00',
              'lastUsedAt': '2026-11-27T12:30:00+01:00',
            },
            {
              'id': '1b6a1c4e-2f3d-4a5b-8c7d-9e0f1a2b3c4d',
              'name': 'Claude',
              'createdAt': '2026-11-28T10:00:00+00:00',
              'lastUsedAt': '2026-11-28T10:00:00+00:00',
              'canWrite': true,
            },
          ]);
        }
        if (request.method == 'DELETE') {
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await api.login(
          const ApiLoginRequest(email: 'member@example.test', password: 'pw'),
        );
        final listed = await api.listConnectors();
        await api.deleteConnector(id);
        invalidList = true;

        expect(listed, hasLength(2));
        expect(listed.first.id, id);
        expect(listed.first.name, 'ChatGPT');
        expect(listed.first.createdAt, DateTime.utc(2026, 11, 27, 10));
        expect(listed.first.lastUsedAt, DateTime.utc(2026, 11, 27, 11, 30));
        // Ohne Feld (ältere Server) nur lesend.
        expect(listed.first.canWrite, isFalse);
        expect(listed.last.canWrite, isTrue);
        await expectLater(api.listConnectors(), throwsFormatException);
        expect(() => api.deleteConnector('../x'), throwsArgumentError);
        expect(requests, [
          'POST /api/v1/auth/login',
          'GET /api/v1/auth/connectors',
          'DELETE /api/v1/auth/connectors/$id',
          'GET /api/v1/auth/connectors',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test('manages passkeys of the signed-in account', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        if (request.uri.path == '/api/v1/auth/login') {
          return _json(request, _tokens(1));
        }
        expect(request.headers.value('authorization'), 'Bearer access-1');
        if (request.uri.path == '/api/v1/auth/passkeys/creation-options') {
          return _json(request, {'optionsJson': '{}', 'state': 'create-state'});
        }
        if (request.uri.path == '/api/v1/auth/passkeys' &&
            request.method == 'POST') {
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'credentialJson': '{"id":"x"}',
            'state': 'create-state',
            'name': 'Gainer iPhone',
          });
          request.response.statusCode = HttpStatus.created;
          return _json(request, {
            'id': 'AQ',
            'name': 'Gainer iPhone',
            'createdAt': '2026-10-20T12:00:00+00:00',
          });
        }
        if (request.uri.path == '/api/v1/auth/passkeys') {
          return _jsonList(request, [
            {
              'id': 'AQ',
              'name': 'Gainer iPhone',
              'createdAt': '2026-10-20T12:00:00+00:00',
            },
          ]);
        }
        if (request.method == 'DELETE') {
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await api.login(
          const ApiLoginRequest(email: 'member@example.test', password: 'pw'),
        );
        final options = await api.passkeyCreationOptions();
        final created = await api.registerPasskey(
          credentialJson: '{"id":"x"}',
          state: options.state,
          name: 'Gainer iPhone',
        );
        final listed = await api.listPasskeys();
        await api.deletePasskey(created.id);

        expect(created.createdAt, DateTime.utc(2026, 10, 20, 12));
        expect(listed.single.name, 'Gainer iPhone');
        expect(() => api.deletePasskey('../x'), throwsArgumentError);
        expect(requests, [
          'POST /api/v1/auth/login',
          'POST /api/v1/auth/passkeys/creation-options',
          'POST /api/v1/auth/passkeys',
          'GET /api/v1/auth/passkeys',
          'DELETE /api/v1/auth/passkeys/AQ',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'sends the password for a passkey and signs every device out',
      () async {
        final requests = <String>[];
        final bodies = <String>[];
        final server = await _TestApiServer.start((request) async {
          requests.add('${request.method} ${request.uri.path}');
          bodies.add(await utf8.decoder.bind(request).join());
          if (request.uri.path == '/api/v1/auth/login') {
            return _json(request, _tokens(1));
          }
          expect(request.headers.value('authorization'), 'Bearer access-1');
          if (request.uri.path == '/api/v1/auth/passkeys/creation-options') {
            return _json(request, {'optionsJson': '{}', 'state': 'state'});
          }
          request.response.statusCode = HttpStatus.noContent;
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          await api.login(
            const ApiLoginRequest(email: 'member@example.test', password: 'pw'),
          );
          await api.passkeyCreationOptions(password: 'pw');
          await api.logoutAll();

          expect(jsonDecode(bodies[1]), {'password': 'pw'});
          expect(api.hasDeviceSession, isFalse);
          expect(requests, [
            'POST /api/v1/auth/login',
            'POST /api/v1/auth/passkeys/creation-options',
            'POST /api/v1/auth/logout-all',
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test(
      'renews an expiring access token once for concurrent requests',
      () async {
        final requests = <String>[];
        final server = await _TestApiServer.start((request) async {
          requests.add('${request.method} ${request.uri.path}');
          if (request.uri.path == '/api/v1/auth/login') {
            return _json(request, _tokens(1));
          }
          if (request.uri.path == '/api/v1/auth/refresh') {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return _json(request, _tokens(2));
          }
          expect(request.headers.value('authorization'), 'Bearer access-2');
          return _json(request, {
            'userId': '11111111-1111-4111-8111-111111111111',
            'email': 'member@example.test',
            'isAccountOperator': false,
          });
        });
        var now = DateTime.utc(2026, 10, 20, 12);
        final rotated = <String>[];
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
          clock: () => now,
        )..onRefreshTokenRotated = (token) async => rotated.add(token);
        try {
          await api.login(
            const ApiLoginRequest(email: 'member@example.test', password: 'pw'),
          );
          now = now.add(const Duration(seconds: 900 - 10));
          await Future.wait([api.getSession(), api.getSession()]);

          expect(rotated, ['refresh-2']);
          expect(requests, [
            'POST /api/v1/auth/login',
            'POST /api/v1/auth/refresh',
            'GET /api/v1/auth/session',
            'GET /api/v1/auth/session',
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test('retries once with a renewed token after a 401', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add(
          '${request.method} ${request.uri.path} '
          '${request.headers.value('authorization')}',
        );
        if (request.uri.path == '/api/v1/auth/login') {
          return _json(request, _tokens(1));
        }
        if (request.uri.path == '/api/v1/auth/refresh') {
          return _json(request, _tokens(2));
        }
        if (request.headers.value('authorization') == 'Bearer access-1') {
          request.response.statusCode = HttpStatus.unauthorized;
          return request.response.close();
        }
        return _json(request, {'products': [], 'page': 1, 'hasMore': false});
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await api.login(
          const ApiLoginRequest(email: 'member@example.test', password: 'pw'),
        );
        final foods = await api.searchFoods(query: 'oats');
        expect(foods.hasMore, isFalse);
        expect(requests, [
          'POST /api/v1/auth/login null',
          'GET /api/v1/foods/search Bearer access-1',
          'POST /api/v1/auth/refresh null',
          'GET /api/v1/foods/search Bearer access-2',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'a rejected refresh token ends the device session without retrying',
      () async {
        final requests = <String>[];
        final server = await _TestApiServer.start((request) async {
          requests.add('${request.method} ${request.uri.path}');
          if (request.uri.path == '/api/v1/auth/refresh') {
            request.response.statusCode = HttpStatus.unauthorized;
            return _json(request, {'code': 'invalid_refresh_token'});
          }
          request.response.statusCode = HttpStatus.unauthorized;
          await request.response.close();
        });
        final secureStorage = _MemorySecureSession()
          ..checkpoint = Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'schemaVersion': 2,
                'apiOrigin': server.origin.origin,
                'userId': '11111111-1111-4111-8111-111111111111',
                'email': 'member@example.test',
                'refreshToken': 'revoked',
              }),
            ),
          );
        final rejected = <SessionRejection>[];
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        )..onSessionRejected = rejected.add;
        final sessions = ApiSessionService(
          api: api,
          secureStorage: secureStorage,
        );
        try {
          expect(await sessions.restore(), isNull);
          expect(rejected, [SessionRejection.expired]);
          expect(api.hasDeviceSession, isFalse);
          expect(secureStorage.checkpoint, isNull);
          expect(requests, [
            'POST /api/v1/auth/refresh',
            'GET /api/v1/auth/session',
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    for (final (code, reason) in [
      ('account_deactivated', SessionRejection.accountDeactivated),
      ('account_deleted', SessionRejection.accountDeleted),
    ]) {
      test('a refresh rejected with $code names the account and keeps the '
          'checkpoint for the caller', () async {
        final server = await _TestApiServer.start((request) async {
          request.response.statusCode = HttpStatus.unauthorized;
          if (request.uri.path == '/api/v1/auth/refresh') {
            request.response.headers.contentType = ContentType(
              'application',
              'problem+json',
            );
            request.response.write(jsonEncode({'status': 401, 'code': code}));
          }
          await request.response.close();
        });
        final secureStorage = _MemorySecureSession()
          ..checkpoint = Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'schemaVersion': 2,
                'apiOrigin': server.origin.origin,
                'userId': '11111111-1111-4111-8111-111111111111',
                'email': 'member@example.test',
                'refreshToken': 'revoked',
              }),
            ),
          );
        final rejected = <SessionRejection>[];
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        )..onSessionRejected = rejected.add;
        final sessions = ApiSessionService(
          api: api,
          secureStorage: secureStorage,
        );
        try {
          await expectLater(
            sessions.restore(),
            throwsA(
              isA<AccountSessionRejectedException>()
                  .having((error) => error.reason, 'reason', reason)
                  .having(
                    (error) => error.accountId,
                    'accountId',
                    '11111111-1111-4111-8111-111111111111',
                  ),
            ),
          );
          expect(rejected, [reason]);
          expect(api.sessionRejection, reason);
          expect(api.hasDeviceSession, isFalse);
          expect(secureStorage.checkpoint, isNotNull);
        } finally {
          api.close();
          await server.close();
        }
      });
    }

    test(
      'deletes an operator account with DELETE and rejects bad ids',
      () async {
        final requests = <String>[];
        final server = await _TestApiServer.start((request) async {
          requests.add('${request.method} ${request.uri.path}');
          if (request.uri.path == '/api/v1/auth/login') {
            return _json(request, _tokens(1));
          }
          if (request.uri.path.endsWith(
            '33333333-3333-4333-8333-333333333333',
          )) {
            request.response.statusCode = HttpStatus.conflict;
            request.response.headers.contentType = ContentType(
              'application',
              'problem+json',
            );
            request.response.write(
              jsonEncode({'status': 409, 'code': 'account_not_deactivated'}),
            );
            return request.response.close();
          }
          expect(request.headers.value('authorization'), 'Bearer access-1');
          request.response.statusCode = HttpStatus.noContent;
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          await api.login(
            const ApiLoginRequest(email: 'a@example.test', password: 'secret'),
          );
          await api.deleteAccount('22222222-2222-4222-8222-222222222222');
          await expectLater(
            api.deleteAccount('33333333-3333-4333-8333-333333333333'),
            throwsA(
              isA<ApiException>()
                  .having((error) => error.statusCode, 'status', 409)
                  .having(
                    (error) => error.code,
                    'code',
                    'account_not_deactivated',
                  ),
            ),
          );
          expect(() => api.deleteAccount('../auth'), throwsArgumentError);
          expect(requests, [
            'POST /api/v1/auth/login',
            'DELETE /api/v1/account-operator/accounts/22222222-2222-4222-8222-222222222222',
            'DELETE /api/v1/account-operator/accounts/33333333-3333-4333-8333-333333333333',
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test(
      'blocks redirects and rejects non-API or cross-origin paths',
      () async {
        var requests = 0;
        final server = await _TestApiServer.start((request) async {
          requests++;
          request.response.statusCode = HttpStatus.found;
          request.response.headers.set(
            HttpHeaders.locationHeader,
            'https://other.example/api/v1/auth/session',
          );
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          await expectLater(
            api.getSession(),
            throwsA(
              isA<ApiException>().having(
                (error) => error.code,
                'code',
                'unsafe_redirect',
              ),
            ),
          );
          expect(requests, 1);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test('surfaces the server account guard as account_changed', () async {
      final server = await _TestApiServer.start((request) async {
        expect(
          request.headers.value('x-gainer-account-id'),
          'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        );
        request.response.statusCode = HttpStatus.conflict;
        return _json(request, {
          'title':
              'The authenticated account does not match this sync profile.',
          'code': 'account_changed',
        });
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await expectLater(
          api.registerSyncClient(
            const SyncClientRegistrationRequest(
              clientId: '22222222-2222-4222-8222-222222222222',
              displayName: 'iPhone',
              protocolVersion: 2,
              takeOverWriting: false,
            ),
            expectedAccountId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.code,
              'code',
              'account_changed',
            ),
          ),
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'binds sync pull response to the expected account in the same request',
      () async {
        final server = await _TestApiServer.start((request) async {
          expect(request.method, 'GET');
          expect(request.uri.path, '/api/v1/sync/changes');
          expect(
            request.headers.value('x-gainer-account-id'),
            'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          );
          return _json(request, {
            'protocolVersion': 2,
            'nextCursor': 0,
            'hasMore': false,
            'batches': [],
          });
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          final result = await api.pullChanges(
            after: 0,
            expectedAccountId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          );
          expect(result.batches, isEmpty);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test('sends account identity on scoped sync writes', () async {
      final requests = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        expect(
          request.headers.value('x-gainer-account-id'),
          'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        );
        return _json(request, {
          'clientId': '22222222-2222-4222-8222-222222222222',
          'displayName': 'iPhone',
          'protocolVersion': 2,
          'isActiveWriter': true,
          'registeredAtUtc': '2026-10-12T12:00:00Z',
          'lastSeenAtUtc': '2026-10-12T12:00:00Z',
        });
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await api.registerSyncClient(
          const SyncClientRegistrationRequest(
            clientId: '22222222-2222-4222-8222-222222222222',
            displayName: 'iPhone',
            protocolVersion: 2,
            takeOverWriting: false,
          ),
          expectedAccountId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        );
        expect(requests, [
          'PUT /api/v1/sync/clients/22222222-2222-4222-8222-222222222222',
        ]);
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'secure session checkpoints are bound to the API origin and version',
      () {
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: Uri.parse('https://api.example.test'),
          ),
        );
        Uint8List checkpoint(Map<String, Object?> values) => Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'schemaVersion': 2,
              'apiOrigin': 'https://api.example.test',
              'userId': '11111111-1111-4111-8111-111111111111',
              'email': 'member@example.test',
              'refreshToken': 'refresh-token',
              ...values,
            }),
          ),
        );
        try {
          expect(
            () => api.restoreSecureCheckpoint(
              checkpoint({'apiOrigin': 'https://different.example'}),
            ),
            throwsA(isA<FormatException>()),
          );
          expect(
            () => api.restoreSecureCheckpoint(
              checkpoint({'schemaVersion': 1, 'cookies': []}),
            ),
            throwsA(isA<FormatException>()),
          );
          expect(
            () => api.restoreSecureCheckpoint(checkpoint({'refreshToken': ''})),
            throwsA(isA<FormatException>()),
          );
          final restored = api.restoreSecureCheckpoint(checkpoint({}));
          expect(restored.userId, '11111111-1111-4111-8111-111111111111');
          expect(api.hasDeviceSession, isTrue);
        } finally {
          api.close();
        }
      },
    );

    test('only HTTPS origins or loopback HTTP origins are accepted', () {
      expect(
        () => ApiConfiguration(apiOrigin: Uri.parse('http://api.example.test')),
        throwsArgumentError,
      );
      expect(
        () => ApiConfiguration(
          apiOrigin: Uri.parse('https://user:password@api.example.test'),
        ),
        throwsArgumentError,
      );
    });

    test('reads, grants and revokes the AI consent', () async {
      final requests = <String>[];
      final bodies = <String>[];
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        bodies.add(await utf8.decoder.bind(request).join());
        if (request.uri.path == '/api/v1/exercises/muscle-suggestions') {
          request.response.statusCode = HttpStatus.forbidden;
          return _json(request, {'status': 403, 'code': 'ai_consent_required'});
        }
        if (request.method == 'DELETE') {
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }
        final granted = request.method == 'PUT';
        return _json(request, {
          'granted': granted,
          'version': granted ? 1 : null,
          'grantedAt': granted ? '2026-12-04T12:00:00+00:00' : null,
          'currentVersion': 1,
        });
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        final initial = await api.getAiConsent();
        expect(initial.granted, isFalse);
        expect(initial.version, isNull);
        expect(initial.currentVersion, 1);

        final granted = await api.grantAiConsent(1);
        expect(granted.granted, isTrue);
        expect(granted.grantedAt, DateTime.utc(2026, 12, 4, 12));
        expect(bodies[1], '{"version":1}');

        await api.revokeAiConsent();
        expect(requests, [
          'GET /api/v1/account/ai-consent',
          'PUT /api/v1/account/ai-consent',
          'DELETE /api/v1/account/ai-consent',
        ]);

        await expectLater(
          api.suggestMuscles(name: 'Rudern', exerciseType: 'strength'),
          throwsA(
            predicate<Object>(
              (error) =>
                  isAiConsentRequired(error) &&
                  error is ApiException &&
                  error.statusCode == 403,
            ),
          ),
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test('reads, grants and revokes the health consent', () async {
      final requests = <String>[];
      final bodies = <String>[];
      var revokeConflict = false;
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        bodies.add(await utf8.decoder.bind(request).join());
        final path = request.uri.path;
        if (path == '/api/v1/sync/changes') {
          request.response.statusCode = HttpStatus.forbidden;
          return _json(request, {
            'status': 403,
            'code': 'health_consent_required',
          });
        }
        if (path == '/api/v1/account-operator/accounts') {
          return _jsonList(request, [
            {
              'accountId': '11111111-1111-4111-8111-111111111111',
              'email': 'revoked@example.test',
              'isActive': false,
              'status': 'deactivated',
              'deletionRequestedAt': '2026-12-05T08:30:00+00:00',
              'deletionRequestReason': 'consent_withdrawn',
            },
            {
              'accountId': '22222222-2222-4222-8222-222222222222',
              'email': 'member@example.test',
              'isActive': true,
              'status': 'active',
              'deletionRequestedAt': null,
              'deletionRequestReason': null,
            },
          ]);
        }
        if (request.method == 'DELETE') {
          if (revokeConflict) {
            request.response.statusCode = HttpStatus.conflict;
            return _json(request, {
              'status': 409,
              'code': 'last_account_operator',
            });
          }
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }
        final granted = request.method == 'PUT';
        return _json(request, {
          'granted': granted,
          'version': granted ? 2 : null,
          'grantedAt': granted ? '2026-12-04T12:00:00+00:00' : null,
          'revokedAt': granted ? null : '2026-12-01T10:00:00+00:00',
          'currentVersion': 2,
        });
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      var required = 0;
      api.onHealthConsentRequired = () => required++;
      try {
        final initial = await api.getHealthConsent();
        expect(initial.granted, isFalse);
        expect(initial.version, isNull);
        expect(initial.revokedAt, DateTime.utc(2026, 12, 1, 10));
        expect(initial.currentVersion, 2);

        final granted = await api.grantHealthConsent(2);
        expect(granted.granted, isTrue);
        expect(granted.version, 2);
        expect(granted.grantedAt, DateTime.utc(2026, 12, 4, 12));
        expect(bodies[1], '{"version":2}');

        await api.revokeHealthConsent();
        expect(requests, [
          'GET /api/v1/account/health-consent',
          'PUT /api/v1/account/health-consent',
          'DELETE /api/v1/account/health-consent',
        ]);

        revokeConflict = true;
        await expectLater(
          api.revokeHealthConsent(),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'statusCode', 409)
                .having((error) => error.code, 'code', 'last_account_operator'),
          ),
        );
        expect(required, 0);

        await expectLater(
          api.pullChanges(
            after: 0,
            limit: 10,
            expectedAccountId: '11111111-1111-4111-8111-111111111111',
          ),
          throwsA(predicate<Object>(isHealthConsentRequired)),
        );
        expect(required, 1);

        final accounts = await api.listAccounts();
        expect(
          accounts.first.deletionRequestedAt,
          DateTime.utc(2026, 12, 5, 8, 30),
        );
        expect(
          accounts.first.deletionRequestReason,
          ApiDeletionRequestReason.consentWithdrawn,
        );
        expect(accounts.first.deletionRequested, isTrue);
        expect(accounts.last.deletionRequestedAt, isNull);
        expect(accounts.last.deletionRequestReason, isNull);
        expect(accounts.last.deletionRequested, isFalse);
      } finally {
        api.close();
        await server.close();
      }
    });

    test(
      'requests the account deletion and counts waiting deletions',
      () async {
        final requests = <String>[];
        var conflict = false;
        final server = await _TestApiServer.start((request) async {
          requests.add('${request.method} ${request.uri.path}');
          final path = request.uri.path;
          if (path == '/api/v1/account/deletion-request') {
            if (conflict) {
              request.response.statusCode = HttpStatus.conflict;
              return _json(request, {
                'status': 409,
                'code': 'last_account_operator',
              });
            }
            request.response.statusCode = HttpStatus.noContent;
            return request.response.close();
          }
          if (path ==
              '/api/v1/account-operator/accounts/deletion-requests/count') {
            return _json(request, {'count': 3});
          }
          if (path == '/api/v1/account-operator/accounts') {
            return _jsonList(request, [
              {
                'accountId': '11111111-1111-4111-8111-111111111111',
                'email': 'leaving@example.test',
                'isActive': false,
                'deletionRequestedAt': '2026-12-05T08:30:00Z',
                'deletionRequestReason': 'deletion_requested',
              },
            ]);
          }
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        final api = ApiClient(
          configuration: ApiConfiguration(
            apiOrigin: server.origin,
            allowInsecureLoopbackForDevelopment: true,
          ),
        );
        try {
          await api.requestAccountDeletion();
          expect(await api.countDeletionRequests(), 3);
          final accounts = await api.listAccounts();
          expect(
            accounts.single.deletionRequestReason,
            ApiDeletionRequestReason.deletionRequested,
          );
          conflict = true;
          await expectLater(
            api.requestAccountDeletion(),
            throwsA(
              isA<ApiException>().having(
                (error) => error.code,
                'code',
                'last_account_operator',
              ),
            ),
          );
          expect(requests, [
            'POST /api/v1/account/deletion-request',
            'GET /api/v1/account-operator/accounts/deletion-requests/count',
            'GET /api/v1/account-operator/accounts',
            'POST /api/v1/account/deletion-request',
          ]);
        } finally {
          api.close();
          await server.close();
        }
      },
    );

    test(
      'only a 403 with health_consent_required counts as missing consent',
      () {
        expect(
          isHealthConsentRequired(
            const ApiException(
              statusCode: 403,
              code: healthConsentRequiredCode,
              message: 'x',
            ),
          ),
          isTrue,
        );
        expect(
          isHealthConsentRequired(
            const ApiException(
              statusCode: 403,
              code: 'forbidden',
              message: 'x',
            ),
          ),
          isFalse,
        );
        expect(isHealthConsentRequired(StateError('x')), isFalse);
      },
    );

    test('drives the Strava integration through the server', () async {
      final requests = <String>[];
      final bodies = <String>[];
      const sessionId = '11111111-2222-4333-8444-555555555555';
      final server = await _TestApiServer.start((request) async {
        requests.add('${request.method} ${request.uri.path}');
        bodies.add(await utf8.decoder.bind(request).join());
        final path = request.uri.path;
        const status = {
          'configured': true,
          'connected': true,
          'needsReconnect': false,
          'athleteName': 'Nic M',
          'exportCardio': true,
          'exportStrength': true,
        };
        if (path == '/api/v1/integrations/strava/authorization') {
          return _json(request, {
            'authorizationUrl':
                'https://www.strava.com/oauth/mobile/authorize?x=1',
          });
        }
        if (path == '/api/v1/integrations/strava' &&
            request.method == 'DELETE') {
          request.response.statusCode = HttpStatus.noContent;
          return request.response.close();
        }
        if (path.startsWith('/api/v1/integrations/strava/exports/cardio/')) {
          if (request.method == 'GET' &&
              requests
                      .where(
                        (r) => r.startsWith(
                          'GET /api/v1/integrations/strava/exports',
                        ),
                      )
                      .length ==
                  1) {
            request.response.statusCode = HttpStatus.notFound;
            return _json(request, {'status': 404, 'code': 'not_found'});
          }
          return _json(request, {
            'kind': 'cardio',
            'resourceId': sessionId,
            'status': request.method == 'POST' ? 'processing' : 'completed',
            'activityId': request.method == 'POST' ? null : 9001,
            'errorCode': null,
            'updatedAtUtc': '2026-10-21T17:00:00Z',
          });
        }
        return _json(request, status);
      });
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      final web = _ScriptedWebAuthentication(
        Uri.parse('gainer://strava?result=connected'),
      );
      final strava = ApiStravaService(api: api, web: web);
      try {
        expect(await strava.connect(), StravaConnectResult.connected);
        expect(web.opened.single.host, 'www.strava.com');
        expect(web.schemes.single, 'gainer');

        final status = await strava.status();
        expect(status.connected, isTrue);
        expect(status.athleteName, 'Nic M');

        final saved = await strava.updateSettings(
          exportCardio: true,
          exportStrength: true,
        );
        expect(saved.exportStrength, isTrue);
        expect(bodies[2], contains('"exportStrength":true'));

        expect(await strava.export(StravaExportKind.cardio, sessionId), isNull);
        final requested = await strava.requestExport(
          StravaExportKind.cardio,
          sessionId,
        );
        expect(requested.status, StravaExportStatus.processing);
        expect(requested.isSending, isTrue);
        final completed = await strava.export(
          StravaExportKind.cardio,
          sessionId,
        );
        expect(completed?.status, StravaExportStatus.completed);
        expect(completed?.activityId, 9001);

        await strava.disconnect();
        expect(requests, [
          'POST /api/v1/integrations/strava/authorization',
          'GET /api/v1/integrations/strava',
          'PUT /api/v1/integrations/strava/settings',
          'GET /api/v1/integrations/strava/exports/cardio/$sessionId',
          'POST /api/v1/integrations/strava/exports/cardio/$sessionId',
          'GET /api/v1/integrations/strava/exports/cardio/$sessionId',
          'DELETE /api/v1/integrations/strava',
        ]);

        web.result = null;
        expect(await strava.connect(), StravaConnectResult.cancelled);
        expect(
          () => api.getStravaExport(StravaExportKind.strength, 'not-a-uuid'),
          throwsArgumentError,
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test('maps Strava export states with safe defaults', () {
      ApiStravaExport parse(String? status) =>
          ApiStravaExport.fromJson({'status': status});
      expect(parse('failed').status, StravaExportStatus.failed);
      expect(parse('failed').isSending, isFalse);
      expect(parse('unknown').status, StravaExportStatus.pending);
      expect(parse(null).isSending, isTrue);
      final empty = ApiStravaStatus.fromJson(const {});
      expect(empty.configured, isFalse);
      expect(empty.connected, isFalse);
      expect(StravaExportKind.strength.wireName, 'strength');
    });

    test('rejects a non-https Strava authorization address', () async {
      final server = await _TestApiServer.start(
        (request) => _json(request, {'authorizationUrl': 'http://evil.test/'}),
      );
      final api = ApiClient(
        configuration: ApiConfiguration(
          apiOrigin: server.origin,
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
      try {
        await expectLater(
          api.beginStravaAuthorization(),
          throwsA(isA<FormatException>()),
        );
      } finally {
        api.close();
        await server.close();
      }
    });
  });

  group('cardio track (#823)', () {
    const account = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const session = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    // Synthetische Punkte am Nullpunkt, keine echten Orte.
    const track = <String, Object?>{
      'offsetsMs': [0, 1000],
      'latitudesE6': [0, 90],
      'longitudesE6': [0, 0],
      'altitudesDm': [null, 12],
    };

    ApiClient client(_TestApiServer server) => ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: server.origin,
        allowInsecureLoopbackForDevelopment: true,
      ),
    );

    test('PUT sends the columns with the account header', () async {
      Object? received;
      final server = await _TestApiServer.start((request) async {
        expect(request.method, 'PUT');
        expect(request.uri.path, '/api/v1/cardio-sessions/$session/track');
        expect(request.headers.value('x-gainer-account-id'), account);
        received = jsonDecode(await utf8.decoder.bind(request).join());
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      });
      final api = client(server);
      try {
        await api.putCardioTrack(session, track, expectedAccountId: account);
        expect(received, track);
      } finally {
        api.close();
        await server.close();
      }
    });

    test('PUT reports a conflict as ApiException 409', () async {
      final server = await _TestApiServer.start((request) async {
        await utf8.decoder.bind(request).join();
        request.response.statusCode = HttpStatus.conflict;
        return _json(request, {'title': 'Track exists.', 'code': 'conflict'});
      });
      final api = client(server);
      try {
        await expectLater(
          api.putCardioTrack(session, track, expectedAccountId: account),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              409,
            ),
          ),
        );
      } finally {
        api.close();
        await server.close();
      }
    });

    test('GET returns the columns and null for 404', () async {
      var calls = 0;
      final server = await _TestApiServer.start((request) async {
        expect(request.method, 'GET');
        expect(request.headers.value('x-gainer-account-id'), account);
        calls++;
        if (calls == 1) return _json(request, track);
        request.response.statusCode = HttpStatus.notFound;
        return _json(request, {'title': 'Not found.', 'code': 'not_found'});
      });
      final api = client(server);
      try {
        expect(
          await api.getCardioTrack(session, expectedAccountId: account),
          track,
        );
        expect(
          await api.getCardioTrack(session, expectedAccountId: account),
          isNull,
        );
      } finally {
        api.close();
        await server.close();
      }
    });
  });
}

Map<String, Object?> _tokens(int generation) => {
  'accessToken': 'access-$generation',
  'expiresIn': 900,
  'refreshToken': 'refresh-$generation',
  'refreshTokenExpiresAt': '2026-12-19T12:00:00Z',
};

Future<void> _jsonList(HttpRequest request, List<Object?> body) async {
  request.response.headers.contentType = ContentType.json;
  request.response.write(jsonEncode(body));
  await request.response.close();
}

Future<void> _json(HttpRequest request, Map<String, Object?> body) async {
  request.response.headers.contentType = ContentType.json;
  request.response.write(jsonEncode(body));
  await request.response.close();
}

class _TestApiServer {
  _TestApiServer(this.server, this.subscription);

  final HttpServer server;
  final StreamSubscription<HttpRequest> subscription;

  Uri get origin =>
      Uri(scheme: 'http', host: server.address.address, port: server.port);

  static Future<_TestApiServer> start(
    Future<void> Function(HttpRequest request) handle,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final subscription = server.listen((request) {
      unawaited(handle(request));
    });
    return _TestApiServer(server, subscription);
  }

  Future<void> close() async {
    await subscription.cancel();
    await server.close(force: true);
  }
}

class _ScriptedPasskeys implements PasskeyPlatform {
  bool cancel = false;
  final challenges = <Uint8List>[];

  @override
  Future<PlatformPasskeyRegistration?> createPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
    required Uint8List userId,
    required String userName,
  }) async => null;

  @override
  Future<PlatformPasskeyAssertion?> assertPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
  }) async {
    expect(relyingPartyId, 'gainer.markfort.xyz');
    if (cancel) return null;
    challenges.add(challenge);
    return PlatformPasskeyAssertion(
      credentialId: Uint8List.fromList([1]),
      clientDataJson: Uint8List.fromList([2]),
      authenticatorData: Uint8List.fromList([3]),
      signature: Uint8List.fromList([4]),
      userHandle: Uint8List.fromList([5]),
    );
  }
}

class _MemorySecureSession implements SecureSessionPlatform {
  Uint8List? checkpoint;

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => checkpoint = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => checkpoint;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async {
    this.checkpoint = Uint8List.fromList(checkpoint);
  }
}

class _ScriptedWebAuthentication implements WebAuthenticationPlatform {
  _ScriptedWebAuthentication(this.result);

  Uri? result;
  final opened = <Uri>[];
  final schemes = <String>[];

  @override
  Future<Uri?> authenticate(Uri url, {required String callbackScheme}) async {
    opened.add(url);
    schemes.add(callbackScheme);
    return result;
  }
}
