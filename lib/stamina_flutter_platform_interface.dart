import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'stamina_flutter_method_channel.dart';

/// Interface de plateforme : une implémentation par canal (MethodChannel par défaut), remplaçable en test.
abstract class StaminaFlutterPlatform extends PlatformInterface {
  StaminaFlutterPlatform() : super(token: _token);

  static final Object _token = Object();
  static StaminaFlutterPlatform _instance = MethodChannelStaminaFlutter();

  static StaminaFlutterPlatform get instance => _instance;

  static set instance(StaminaFlutterPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<void> configure(Map<String, Object?> config);
  Future<void> sendEvent(String name, String? subtype, Map<String, Object?>? params);
  Future<void> trackOnboardingStep(String stepName, int? step, Map<String, Object?>? params);
  Future<void> setCustomerUserId(String customerUserId);
  Future<String> deviceUserId();
  Future<Map<String, Object?>?> attribution();
  Future<Map<String, Object?>?> refreshAttribution();
  Future<bool> requestTrackingAuthorization();
  Future<String> trackingStatus();
  Future<String?> syncAdvertisingId();
  Future<Map<String, Object?>> sendTestEvent();
  Future<Map<String, Object?>> deviceInfo();
  Future<void> flush();
  Future<void> clearData();
  Future<bool> isInitialized();
  Future<bool> isDisabled();
  Future<String> sdkVersion();
}
