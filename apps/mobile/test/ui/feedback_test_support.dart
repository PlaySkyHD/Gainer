import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zeichnet ausgelöste Haptik auf, z. B. `HapticFeedbackType.lightImpact`.
/// Andere Plattformaufrufe antworten leer.
List<String> recordHaptics(WidgetTester tester) {
  final haptics = <String>[];
  const codec = JSONMethodCodec();
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    SystemChannels.platform.name,
    (message) async {
      final call = codec.decodeMethodCall(message);
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return codec.encodeSuccessEnvelope(null);
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      SystemChannels.platform.name,
      null,
    ),
  );
  return haptics;
}

const hapticConfirm = 'HapticFeedbackType.lightImpact';
const hapticDelete = 'HapticFeedbackType.mediumImpact';
const hapticSelection = 'HapticFeedbackType.selectionClick';
const hapticHeavy = 'HapticFeedbackType.heavyImpact';
const hapticSuccess = 'HapticFeedbackType.successNotification';
const hapticWarning = 'HapticFeedbackType.warningNotification';
const hapticError = 'HapticFeedbackType.errorNotification';
