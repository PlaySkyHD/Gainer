import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

class PigeonYearReviewSoundPlatform implements YearReviewSoundPlatform {
  PigeonYearReviewSoundPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<void> play(YearReviewSound sound) =>
      _api.playYearReviewSound(sound.name);

  @override
  Future<void> stop() => _api.stopYearReviewSound();
}
