import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

List<Map<String, dynamic>> _sentEntries(NutritionEntry entry) {
  final body = NutritionDay(localDate: '2026-12-06', entries: [entry]).toJson();
  final mutation = LocalMutation(
    mutationId: '33333333-3333-4333-8333-333333333333',
    accountId: '11111111-1111-4111-8111-111111111111',
    aggregateType: 'nutrition-day',
    aggregateId: '22222222-2222-4222-8222-222222222222',
    sequence: 1,
    status: LocalMutationStatus.pending,
    createdAtUtc: DateTime.utc(2026),
    operation: LocalMutationOperation.update,
    baseVersion: 1,
    body: body,
  );
  final payload =
      SyncPayloadCodec.serverPayload(mutation, body, 1)!
          as Map<String, dynamic>;
  return (payload['entries'] as List).cast<Map<String, dynamic>>();
}

NutritionEntry _entry({NutritionTime? localTime}) => NutritionEntry(
  entryId: 'e1',
  meal: NutritionMeal.breakfast,
  position: 0,
  productName: 'Kaffee',
  brand: null,
  amountGrams: 200,
  per100Grams: const NutritionTotals(kilocalories: 2),
  source: null,
  localTime: localTime,
);

void main() {
  test('the chosen entry time reaches the server', () {
    final sent = _sentEntries(_entry(localTime: const NutritionTime(9, 15)))
        .single;

    expect(sent, containsPair('localTime', '09:15'));
  });

  test('an entry without time sends none, so the server keeps its own', () {
    expect(_sentEntries(_entry()).single.containsKey('localTime'), isFalse);
  });
}
