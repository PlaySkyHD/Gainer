import 'scenarios_checkin.dart';
import 'scenarios_more.dart';
import 'scenarios_nutrition.dart';
import 'scenarios_overview.dart';
import 'scenarios_training.dart';
import 'scenarios_training_r2.dart';
import 'screenshot_harness.dart';

/// Alle Zustände, die `tool/screenshots.sh` aufnimmt, nach Bereichen in
/// `scenarios_<bereich>.dart`. Jeder Ablauf beginnt frisch in der App mit
/// dem Fixture-Konto (richData). Die ID wird zum Dateinamen.
final screenshotScenarios = <ScreenshotScenario>[
  ...overviewScenarios,
  ...checkinScenarios,
  ...nutritionScenarios,
  ...trainingScenarios,
  ...trainingR2Scenarios,
  ...moreScenarios,
];
