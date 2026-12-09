import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/features/dictation/dictation_controller.dart';
import 'package:gainer_mobile/ui/features/nutrition/meal_dictation_controller.dart';

void main() {
  test('cuts the dictated text at the field limit', () async {
    final platform = _Dictation()..transcript = 'b' * 20;
    final text = TextEditingController(text: 'aaaa');
    final controller = DictationController(
      platform: platform,
      text: text,
      maxLength: 10,
      pollInterval: const Duration(milliseconds: 5),
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.finish(timeout: const Duration(seconds: 10));

    expect(text.text, 'aaaa bbbbb');
    expect(controller.message, DictationController.cutMessage);
  });

  test('the limit counts UTF-16 units and keeps emoji whole', () async {
    final platform = _Dictation()..transcript = 'bbbb😀😀';
    final text = TextEditingController(text: 'aaaa');
    final controller = DictationController(
      platform: platform,
      text: text,
      maxLength: 10,
      pollInterval: const Duration(milliseconds: 5),
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.finish(timeout: const Duration(seconds: 10));

    expect(text.text, 'aaaa bbbb');
    expect(limitUtf16Length('ab😀', 3), 'ab');
    expect(limitUtf16Length('ab😀', 4), 'ab😀');
  });

  test(
    'typed text over the limit stays and the dictation is dropped',
    () async {
      final platform = _Dictation()..transcript = 'bbb';
      final typed = 'a' * 12;
      final text = TextEditingController(text: typed);
      final controller = DictationController(
        platform: platform,
        text: text,
        maxLength: 10,
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(controller.dispose);

      await controller.start();
      await controller.finish(timeout: const Duration(seconds: 10));

      expect(text.text, typed);
      expect(controller.message, DictationController.cutMessage);
    },
  );

  test('a failed recognition names what to type instead', () async {
    for (final (controller, expected) in [
      (
        DictationController(
          platform: _Dictation(startStatus: DictationStatus.failed),
          text: TextEditingController(),
        ),
        'Das Diktat hat nichts erkannt. Versuche es erneut oder tippe den Text ein.',
      ),
      (
        MealDictationController(
          platform: _Dictation(startStatus: DictationStatus.failed),
          text: TextEditingController(),
        ),
        'Das Diktat hat nichts erkannt. Versuche es erneut oder tippe die Mahlzeit ein.',
      ),
    ]) {
      await controller.start();
      expect(controller.message, expected);
      controller.dispose();
    }
  });
}

class _Dictation implements DictationPlatform {
  _Dictation({this.startStatus = DictationStatus.listening});

  final DictationStatus startStatus;
  DictationStatus status = DictationStatus.idle;
  String transcript = '';

  @override
  Future<DictationState> startDictation({required String localeId}) async {
    status = startStatus;
    return _state;
  }

  @override
  Future<DictationState> readDictation() async => _state;

  @override
  Future<void> stopDictation() async => status = DictationStatus.finished;

  @override
  Future<void> cancelDictation() async => status = DictationStatus.idle;

  DictationState get _state =>
      DictationState(status: status, transcript: transcript);
}
