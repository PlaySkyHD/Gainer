import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';

import '../cardio/cardio_test_support.dart' hide testId;
import 'training_test_support.dart';

/// Cardio über demselben Speicher und derselben Uhr wie [harness], damit eine
/// aus einem Block gestartete Einheit im Training erscheint. [harness] braucht
/// `cardio: true`.
class BlockCardio {
  BlockCardio(TrainingHarness harness) {
    final repository = harness.repository.cardio!;
    session = CardioSessionController(
      repository: repository,
      platform: platform,
      notifications: FakeNotifications(),
      trainingPreferences: TrainingPreferences(store: repository.store),
      autoPoll: false,
      clock: () => harness.now,
    );
    final health = FakeCardioHealth();
    feature = CardioFeature(
      repository: repository,
      session: session,
      health: CardioHealthExporter(
        store: repository.store,
        repository: repository,
        platform: health,
        authorization: HealthAuthorization(platform: health),
      ),
    );
  }

  final platform = FakeHeartRate();
  late final CardioSessionController session;
  late final CardioFeature feature;

  void dispose() => session.dispose();
}
