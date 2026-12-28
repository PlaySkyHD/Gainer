import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

class PigeonPendingRemovalPlatform implements PendingRemovalPlatform {
  PigeonPendingRemovalPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<List<String>> readPendingRemovals() =>
      _api.readPendingAccountRemovals();

  @override
  Future<void> addPendingRemoval(String accountId) =>
      _api.addPendingAccountRemoval(accountId);

  @override
  Future<void> removePendingRemoval(String accountId) =>
      _api.removePendingAccountRemoval(accountId);
}
