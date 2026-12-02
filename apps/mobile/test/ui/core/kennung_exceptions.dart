/// Abschnittsköpfe, die die Kennungsregel (Spec 4.3, Punkt 3: höchstens
/// zwei Wörter aus Buchstaben und 20 Zeichen) nicht erfüllen. Sie fallen zur
/// Laufzeit auf Geist `footnote` zurück (`gainerSectionTitle`).
///
/// `kennung_rules_test.dart` prüft jeden `header: '…'` und
/// `GainerSectionHeader(title: '…')` in `lib/` gegen diese Liste:
///
/// - Ein neuer zu langer Kopf, der hier fehlt, lässt den Test scheitern.
/// - Ein Eintrag, dessen Kopf es nicht mehr gibt oder der inzwischen passt,
///   ebenfalls: Die Liste darf nur schrumpfen.
///
/// Zugeordnet wird über Datei und Text; die Zeile ist nur ein Hinweis und
/// darf veralten. `text` ist der Inhalt des Literals wie im Quelltext,
/// Interpolationen eingeschlossen. Die Bereichspakete kürzen ihre Einträge
/// oder behalten sie begründet (Spec 12.3); in Paket Z bleiben nur
/// begründete Rückfälle (dynamische Texte, Eigennamen).
library;

/// Ein Abschnittskopf, der auf Geist zurückfällt.
typedef KennungException = ({String file, int line, String text});

/// Stand P0c (Graphit Signal): 16 feste und 3 dynamische Köpfe; dazu ein
/// dynamischer Kopf aus main (#420), den Paket C Essen kürzt.
const List<KennungException> kennungExceptions = [
  (
    file: 'lib/ui/core/shell/mobile_shell.dart',
    line: 422,
    text: 'Training & Gesundheit',
  ),
  (
    file: 'lib/ui/features/access/connector_guide_screen.dart',
    line: 70,
    text: 'Gut zu wissen',
  ),
  (
    file: 'lib/ui/features/body/health/health_review_screen_cupertino.dart',
    line: 74,
    text: 'Automatisch übernehmen',
  ),
  (
    file: 'lib/ui/features/body/health/health_review_screen_cupertino.dart',
    line: 309,
    text: 'Workouts nach Apple Health',
  ),
  (
    file: 'lib/ui/features/body/resting_history_card.dart',
    line: 39,
    text: 'Ruhepuls und HRV',
  ),
  (
    file: 'lib/ui/features/cardio/cardio_hrv_measurement_screen.dart',
    line: 307,
    text: 'Ruhepuls für die Zonen',
  ),
  (
    file: 'lib/ui/features/licenses/licenses_screen.dart',
    line: 28,
    text: 'Produkte (Open Food Facts)',
  ),
  // Dynamisch: Anbieter als Eigenname, etwa „Open Food Facts“; bleibt
  // begründet (Paket C).
  (
    file: 'lib/ui/features/nutrition/nutrition_screen_cupertino.dart',
    line: 2156,
    text: r'Vorschlag prüfen · ${estimate.provider}',
  ),
  (
    file: 'lib/ui/features/sync/sync_screen.dart',
    line: 437,
    text: 'Auf dieses Gerät wechseln',
  ),
  (
    file: 'lib/ui/features/training/exercise_links_widgets.dart',
    line: 164,
    text: 'Anteil am Wochenvolumen',
  ),
  (
    file: 'lib/ui/features/training/exercise_statistics_screen.dart',
    line: 838,
    text: 'Entwicklung (3 Monate)',
  ),
  (
    file: 'lib/ui/features/training/muscle_map_screen.dart',
    line: 188,
    text: 'Sätze je Muskel',
  ),
  (
    file: 'lib/ui/features/training/plan_editor_screen.dart',
    line: 581,
    text: 'Gewichte übernehmen aus',
  ),
];
