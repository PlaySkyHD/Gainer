import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_format.dart';
import 'package:gainer_mobile/ui/features/training/training_format.dart';

void main() {
  test('Uhr-Dauern als m:ss ohne führende Null, ab einer Stunde h:mm:ss', () {
    expect(formatClockDuration(const Duration(minutes: 3)), '3:00');
    expect(formatClockDuration(const Duration(seconds: 45)), '0:45');
    expect(
      formatClockDuration(const Duration(minutes: 12, seconds: 5)),
      '12:05',
    );
    expect(
      formatClockDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(formatClockDuration(const Duration(seconds: -5)), '0:00');
  });

  test('Pausen-Countdown und Trainingszeit folgen derselben Regel', () {
    expect(formatRestTimerCountdown(180), '3:00');
    expect(formatRestTimerCountdown(45), '0:45');
    expect(formatRestTimerCountdown(-1), '0:00');
    expect(formatElapsed(Duration.zero), '0:00');
    expect(formatElapsed(const Duration(minutes: 52, seconds: 9)), '52:09');
    expect(
      formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });
}
