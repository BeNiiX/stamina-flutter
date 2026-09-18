import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'stamina_flutter_platform_interface.dart';

/// Canal `io.getstamina/stamina` vers StaminaKit (iOS) / stamina-android. Aucune logique ici :
/// les cœurs natifs portent la file, les sessions, les signaux et la conformité.
class MethodChannelStaminaFlutter extends StaminaFlutterPlatform {
  @visibleForTesting
  final MethodChannel channel = const MethodChannel('io.getstamina/stamina');

  Map<String, Object?>? _map(Object? v) => v == null ? null : Map<String, Object?>.from(v as Map);

  @override
  Future<void> configure(Map<String, Object?> config) => channel.invokeMethod<void>('configure', config);

  @override
  Future<void> sendEvent(String name, String? subtype, Map<String, Object?>? params) =>
      channel.invokeMethod<void>('sendEvent', {'name': name, 'subtype': subtype, 'params': params});

  @override
  Future<void> trackOnboardingStep(String stepName, int? step, Map<String, Object?>? params) =>
      channel.invokeMethod<void>('trackOnboardingStep', {'stepName': stepName, 'step': step, 'params': params});

  @override
  Future<void> setCustomerUserId(String customerUserId) =>
      channel.invokeMethod<void>('setCustomerUserId', {'customerUserId': customerUserId});

  @override
  Future<String> deviceUserId() async => (await channel.invokeMethod<String>('deviceUserId')) ?? '';

  @override
  Future<Map<String, Object?>?> attribution() async => _map(await channel.invokeMethod<Object?>('attribution'));

  @override
  Future<Map<String, Object?>?> refreshAttribution() async =>
      _map(await channel.invokeMethod<Object?>('refreshAttribution'));

  @override
  Future<bool> requestTrackingAuthorization() async =>
      (await channel.invokeMethod<bool>('requestTrackingAuthorization')) ?? false;

  @override
  Future<String> trackingStatus() async => (await channel.invokeMethod<String>('trackingStatus')) ?? 'unavailable';

  @override
  Future<String?> syncAdvertisingId() => channel.invokeMethod<String?>('syncAdvertisingId');

  @override
  Future<Map<String, Object?>> sendTestEvent() async =>
      _map(await channel.invokeMethod<Object?>('sendTestEvent')) ?? {'success': false, 'message': 'no response'};

  @override
  Future<Map<String, Object?>> deviceInfo() async => _map(await channel.invokeMethod<Object?>('deviceInfo')) ?? {};

  @override
  Future<void> flush() => channel.invokeMethod<void>('flush');

  @override
  Future<void> clearData() => channel.invokeMethod<void>('clearData');

  @override
  Future<bool> isInitialized() async => (await channel.invokeMethod<bool>('isInitialized')) ?? false;

  @override
  Future<bool> isDisabled() async => (await channel.invokeMethod<bool>('isDisabled')) ?? false;

  @override
  Future<String> sdkVersion() async => (await channel.invokeMethod<String>('sdkVersion')) ?? 'unknown';
}
