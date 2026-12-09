import '../dictation/dictation_controller.dart';

/// Schreibt das Diktat live in das Beschreibungsfeld der Mahlzeiten-Schätzung.
/// Vorhandener Text bleibt stehen, das Diktat wird angehängt.
class MealDictationController extends DictationController {
  MealDictationController({
    required super.platform,
    required super.text,
    super.localeId,
    super.pollInterval,
  }) : super(
         failedMessage: 'Das Diktat hat nichts erkannt. Versuche es erneut oder tippe die Mahlzeit ein.',
       );
}
