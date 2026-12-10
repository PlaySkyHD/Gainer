import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';

void main() {
  test('Standardwerte: Aufwärmen 2:00, Normal 3:00', () {
    expect(TrainingRestSettings.defaults.warmupRestSeconds, 120);
    expect(TrainingRestSettings.defaults.normalRestSeconds, 180);
    expect(TrainingRestSettings.defaults.secondsFor(RestKind.warmup), 120);
    expect(TrainingRestSettings.defaults.secondsFor(RestKind.normal), 180);
    expect(StoredTrainingRestSettings.unsaved.saved, isFalse);
    expect(StoredTrainingRestSettings.unsaved.pending, isFalse);
  });

  test('Grenzen 5 s bis 30 min', () {
    expect(TrainingRestSettings.isValidRestSeconds(5), isTrue);
    expect(TrainingRestSettings.isValidRestSeconds(1800), isTrue);
    expect(TrainingRestSettings.isValidRestSeconds(4), isFalse);
    expect(TrainingRestSettings.isValidRestSeconds(1801), isFalse);
    expect(TrainingRestSettings.isValidRestSeconds(null), isFalse);
    expect(
      () => const TrainingRestSettings(warmupRestSeconds: 4).requireValid(),
      throwsArgumentError,
    );
    expect(
      () => const TrainingRestSettings(normalRestSeconds: 1801).requireValid(),
      throwsArgumentError,
    );
    const TrainingRestSettings(
      warmupRestSeconds: 5,
      normalRestSeconds: 1800,
    ).requireValid();
  });

  test('JSON: beide Werte hin und zurück, fehlende als Standard', () {
    const settings = TrainingRestSettings(
      warmupRestSeconds: 90,
      normalRestSeconds: 240,
    );
    expect(settings.toJson(), {
      'warmupRestSeconds': 90,
      'normalRestSeconds': 240,
      'suggestionsAsPreviousValues': true,
      'showSuggestionHint': true,
    });
    expect(TrainingRestSettings.fromJson(settings.toJson()), settings);
    expect(
      TrainingRestSettings.fromJson({'warmupRestSeconds': 90.0}),
      const TrainingRestSettings(warmupRestSeconds: 90),
    );
  });

  test('Trainingsvorgaben: standardmäßig an, aus JSON gelesen', () {
    expect(TrainingRestSettings.defaults.suggestionsAsPreviousValues, isTrue);
    expect(TrainingRestSettings.defaults.showSuggestionHint, isTrue);
    const off = TrainingRestSettings(showSuggestionHint: false);
    expect(TrainingRestSettings.fromJson(off.toJson()), off);
    expect(off.differingFrom(TrainingRestSettings.defaults), {
      TrainingRestSettingsField.showSuggestionHint,
    });
    expect(
      () => TrainingRestSettings.fromJson({'showSuggestionHint': 'false'}),
      throwsFormatException,
    );
  });

  test('JSON: ungültige Werte werfen FormatException', () {
    for (final value in [4, 1801, 90.5, '90']) {
      expect(
        () => TrainingRestSettings.fromJson({'normalRestSeconds': value}),
        throwsFormatException,
        reason: '$value',
      );
    }
  });

  test('differingFrom nennt nur abweichende Felder', () {
    const base = TrainingRestSettings();
    expect(base.differingFrom(base), isEmpty);
    expect(base.copyWith(warmupRestSeconds: 90).differingFrom(base), {
      TrainingRestSettingsField.warmupRestSeconds,
    });
  });
}
