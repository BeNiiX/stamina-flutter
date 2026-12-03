import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stamina_flutter/stamina_flutter.dart';
import 'package:stamina_flutter/stamina_flutter_method_channel.dart';

/// Pont RevenueCat factice : rejoue les trois situations couvertes par la spec §9.
class FakePurchases implements StaminaPurchasesBridge {
  FakePurchases({required this.anonymous, required this.appUserId});
  bool anonymous;
  String appUserId;
  final loggedIn = <String>[];
  Map<String, String>? attributes;

  @override
  Future<bool> isAnonymous() async => anonymous;
  @override
  Future<String> appUserID() async => appUserId;
  @override
  Future<void> logIn(String id) async {
    loggedIn.add(id);
    appUserId = id;
    anonymous = false;
  }

  @override
  Future<void> setAttributes(Map<String, String> a) async => attributes = a;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final platform = MethodChannelStaminaFlutter();
  final calls = <MethodCall>[];
  Object? Function(MethodCall call)? responder;

  setUp(() {
    calls.clear();
    responder = null;
    StaminaFlutterPlatform.instance = platform;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(platform.channel, (call) async {
      calls.add(call);
      return responder?.call(call);
    });
  });

  test('configure choisit la clé de la plateforme et transmet la config', () async {
    await Stamina.configureWith(const StaminaConfig(apiKey: 'stam_ios_test_x', endpoint: 'http://127.0.0.1:4999', deviceUserId: 'd1'));
    expect(calls.single.method, 'configure');
    expect(calls.single.arguments, {
      'apiKey': 'stam_ios_test_x',
      'endpoint': 'http://127.0.0.1:4999',
      'deviceUserId': 'd1',
      'customerUserId': null,
      'autoTrackSessions': true,
      'environment': null,
    });
  });

  group('environment (spec §13)', () {
    test('configure transmet la valeur brute au natif, qui la normalise', () async {
      await Stamina.configure(apiKey: 'stam_ios_test_x', environment: ' Staging ');
      expect(calls.single.method, 'configure');
      expect((calls.single.arguments as Map)['environment'], ' Staging ');
    });

    test('configureWith transmet aussi une valeur vide (ignorée en silence côté natif)', () async {
      await Stamina.configureWith(const StaminaConfig(apiKey: 'stam_ios_test_x', environment: ''));
      expect((calls.single.arguments as Map)['environment'], '');
    });

    test('sans option : null, le natif lit son réglage de build puis détecte', () async {
      await Stamina.configure(apiKey: 'stam_ios_test_x');
      final args = calls.single.arguments as Map;
      expect(args.containsKey('environment'), true);
      expect(args['environment'], isNull);
    });

    test('deviceInfo expose la valeur résolue par le natif', () async {
      responder = (c) => c.method == 'deviceInfo' ? {'environment': 'staging', 'sdk_platform': 'flutter'} : null;
      expect((await Stamina.deviceInfo())['environment'], 'staging');
    });
  });

  test('sendEvent / trackOnboardingStep / setCustomerUserId : arguments nommés comme le natif', () async {
    await Stamina.sendEvent('purchase', params: {'revenue': 9.99, 'currency': 'EUR'});
    await Stamina.trackOnboardingStep('choose_goal', step: 2, params: {'extra': 1});
    await Stamina.setCustomerUserId('cust-1');
    expect(calls.map((c) => c.method).toList(), ['sendEvent', 'trackOnboardingStep', 'setCustomerUserId']);
    expect(calls[0].arguments, {'name': 'purchase', 'subtype': null, 'params': {'revenue': 9.99, 'currency': 'EUR'}});
    expect(calls[1].arguments, {'stepName': 'choose_goal', 'step': 2, 'params': {'extra': 1}});
    expect(calls[2].arguments, {'customerUserId': 'cust-1'});
  });

  test('attribution : Map natif → AttributionResult, null conservé', () async {
    responder = (c) => c.method == 'attribution'
        ? {'status': 'resolved', 'isAttributed': true, 'source': 'source:tiktok_ads:x', 'label': 'TikTok Ads', 'method': 'probabilistic', 'matchedAt': '2026-09-18T10:00:00Z'}
        : null;
    final a = await Stamina.attribution();
    expect(a!.status, 'resolved');
    expect(a.isAttributed, true);
    expect(a.source, 'source:tiktok_ads:x');
    expect(a.method, 'probabilistic');
    responder = (_) => null;
    expect(await Stamina.refreshAttribution(), isNull);
  });

  test('trackingStatus / sendTestEvent / isDisabled : décodage', () async {
    responder = (c) => switch (c.method) {
          'trackingStatus' => 'not_determined',
          'sendTestEvent' => {'success': true, 'message': 'STAMINA connected'},
          'isDisabled' => false,
          _ => null,
        };
    expect(await Stamina.trackingStatus(), TrackingStatus.notDetermined);
    final t = await Stamina.sendTestEvent();
    expect(t.success, true);
    expect(t.message, 'STAMINA connected');
    expect(await Stamina.isDisabled, false);
  });

  group('linkRevenueCat (spec §9)', () {
    setUp(() => responder = (c) => c.method == 'deviceUserId' ? 'device-123' : null);

    test('RC anonyme → logIn(deviceUserId), method login, attribut posé', () async {
      final rc = FakePurchases(anonymous: true, appUserId: r'$RCAnonymousID:abc');
      final r = await Stamina.linkRevenueCat(rc);
      expect(rc.loggedIn, ['device-123']);
      expect(r.method, 'login');
      expect(r.attributeSet, true);
      expect(rc.attributes, {'stamina_device_user_id': 'device-123'});
      expect(calls.where((c) => c.method == 'setCustomerUserId'), isEmpty);
    });

    test('RC déjà sur le même id → same', () async {
      final r = await Stamina.linkRevenueCat(FakePurchases(anonymous: false, appUserId: 'device-123'));
      expect(r.method, 'same');
    });

    test('RC identifié par l\'app → customer + setCustomerUserId', () async {
      final r = await Stamina.linkRevenueCat(FakePurchases(anonymous: false, appUserId: 'user-42'));
      expect(r.method, 'customer');
      expect(calls.where((c) => c.method == 'setCustomerUserId').single.arguments, {'customerUserId': 'user-42'});
    });

    test('pont qui lève → ne lève jamais, method attribute', () async {
      final rc = _ThrowingPurchases();
      final r = await Stamina.linkRevenueCat(rc);
      expect(r.method, 'attribute');
      expect(r.attributeSet, false);
    });
  });
}

class _ThrowingPurchases implements StaminaPurchasesBridge {
  @override
  Future<bool> isAnonymous() async => throw StateError('RC down');
  @override
  Future<String> appUserID() async => throw StateError('RC down');
  @override
  Future<void> logIn(String appUserID) async => throw StateError('RC down');
  @override
  Future<void> setAttributes(Map<String, String> attributes) async => throw StateError('RC down');
}
