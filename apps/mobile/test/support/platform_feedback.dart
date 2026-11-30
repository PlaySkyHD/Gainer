import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zeichnet Haptik über den Plattformkanal auf, etwa
/// `HapticFeedbackType.lightImpact` oder `HapticFeedbackType.errorNotification`.
/// VoiceOver-Ansagen liefert `tester.takeAnnouncements()`.
class HapticRecorder {
  HapticRecorder(WidgetTester tester) {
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
  }

  final haptics = <String>[];
}
