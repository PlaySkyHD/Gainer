import 'nutrition.dart';

/// Zuletzt gegessene Menge eines Lebensmittels: Gramm und, wenn in Stück
/// erfasst, die Stückzahl. [recency] ordnet Portionen über alle Lebensmittel:
/// kleiner ist neuer.
class RecentPortion {
  const RecentPortion({
    required this.grams,
    required this.recency,
    this.pieces,
  });

  final double grams;
  final double? pieces;
  final int recency;
}

/// Ein Lebensmittel aus „Zuletzt verwendet“ mit der gewohnten Menge, auch
/// manuell erfasste (ohne [source]). Nährwerte und Stückgewicht stammen vom
/// jüngsten Eintrag.
class RecentFood {
  const RecentFood({
    required this.entryId,
    required this.name,
    required this.brand,
    required this.per100Grams,
    required this.source,
    required this.last,
    required this.lastByMeal,
    this.pieceGrams,
  });

  /// ID des jüngsten Eintrags; der Server nennt sie `recentEntryId`.
  final String entryId;
  final String name;
  final String? brand;
  final NutritionTotals per100Grams;

  /// Null für manuell erfasste Lebensmittel.
  final NutritionSource? source;
  final double? pieceGrams;

  /// Jüngste Portion über alle Mahlzeiten.
  final RecentPortion last;

  /// Jüngste Portion je Mahlzeit, in der das Lebensmittel vorkam.
  final Map<NutritionMeal, RecentPortion> lastByMeal;

  /// Gewohnte Menge in [meal], sonst die jüngste überhaupt.
  RecentPortion portionFor(NutritionMeal meal) => lastByMeal[meal] ?? last;
}

/// „Zuletzt verwendet“ aus allen [days], auch manuell erfasste Lebensmittel.
/// Neueste zuerst nach dem Kalendertag des Eintrags (nicht nach der letzten
/// Änderung des Tages), innerhalb eines Tages die spätere Mahlzeit und
/// Position zuerst. Gleich sind Name, Marke (ohne Groß-/Kleinschreibung) und
/// Barcode. Höchstens [limit] verschiedene Lebensmittel. Der Server rechnet
/// dieselbe Regel (Fixture `contracts/fixtures/recent-foods.json`).
List<RecentFood> recentFoodsFrom(
  List<NutritionDay> days, {
  required int limit,
}) {
  final uses =
      [
        for (final day in days)
          for (final entry in day.entries) (date: day.localDate, entry: entry),
      ]..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        if (byDate != 0) return byDate;
        final byMeal = b.entry.meal.index.compareTo(a.entry.meal.index);
        if (byMeal != 0) return byMeal;
        return b.entry.position.compareTo(a.entry.position);
      });
  final foods =
      <
        String,
        ({
          NutritionEntry newest,
          RecentPortion last,
          Map<NutritionMeal, RecentPortion> byMeal,
        })
      >{};
  for (final (index, use) in uses.indexed) {
    final entry = use.entry;
    final key =
        '${entry.productName.toLowerCase()}|${entry.brand?.toLowerCase() ?? ''}|${entry.source?.barcode ?? ''}';
    final portion = RecentPortion(
      grams: entry.amountGrams,
      pieces: entry.pieceCount,
      recency: index,
    );
    final known = foods[key];
    if (known != null) {
      known.byMeal.putIfAbsent(entry.meal, () => portion);
    } else if (foods.length < limit) {
      foods[key] = (
        newest: entry,
        last: portion,
        byMeal: {entry.meal: portion},
      );
    }
  }
  return List.unmodifiable([
    for (final food in foods.values)
      RecentFood(
        entryId: food.newest.entryId,
        name: food.newest.productName,
        brand: food.newest.brand,
        per100Grams: food.newest.per100Grams,
        source: food.newest.source,
        pieceGrams: food.newest.pieceGrams,
        last: food.last,
        lastByMeal: Map.unmodifiable(food.byMeal),
      ),
  ]);
}
