/// STAMINA — SDK d'attribution pour Flutter.
///
/// Fine couche Dart au-dessus des SDK natifs StaminaKit (iOS) et stamina-android : les sessions,
/// l'install, le jeton AdServices, l'IDFA après le consentement ATT, le GAID, l'Install Referrer, la
/// file hors ligne et le kill-switch sont gérés par le natif. Rien à brancher.
///
/// ```dart
/// await Stamina.configure(iosApiKey: 'stam_ios_live_…', androidApiKey: 'stam_android_live_…');
/// await Stamina.sendEvent('purchase', params: {'revenue': 9.99, 'currency': 'EUR'});
/// await Stamina.trackOnboardingStep('choose_goal', step: 2);
/// await Stamina.linkRevenueCat(bridge);   // identité partagée RevenueCat
/// ```
library;

import 'dart:io' show Platform;

import 'stamina_flutter_platform_interface.dart';

export 'stamina_flutter_platform_interface.dart' show StaminaFlutterPlatform;

/// Statut ATT (iOS). Toujours `authorized` sur Android.
enum TrackingStatus {
  authorized,
  denied,
  restricted,
  notDetermined,
  unavailable;

  static TrackingStatus fromWire(String s) => switch (s) {
        'authorized' => TrackingStatus.authorized,
        'denied' => TrackingStatus.denied,
        'restricted' => TrackingStatus.restricted,
        'not_determined' => TrackingStatus.notDetermined,
        _ => TrackingStatus.unavailable,
      };
}

class StaminaConfig {
  const StaminaConfig({
    required this.apiKey,
    this.endpoint,
    this.deviceUserId,
    this.customerUserId,
    this.autoTrackSessions = true,
    this.environment,
  });

  /// Clé plateforme (`stam_ios_live_…` / `stam_android_live_…`).
  final String apiKey;

  /// Force une adresse unique (désactive le repli). Tests.
  final String? endpoint;

  /// Forcer l'identifiant (sinon UUID généré et persisté au 1er lancement). À partager avec RevenueCat.
  final String? deviceUserId;

  /// Identifiant interne (opaque/hashé, jamais de PII brute). Retry automatique.
  final String? customerUserId;

  /// Sessions automatiques (session_start / session_end, timeout 30 min).
  final bool autoTrackSessions;

  /// Environnement du build, pour sortir les builds de test des chiffres (seul `production` compte).
  /// Branchez-y votre propre variable (`--dart-define=APP_ENV=staging`, flavor…). Jeton
  /// `[a-z0-9_-]{1,32}` après normalisation par le SDK natif (espaces retirés, minuscules ;
  /// `prod` → `production`, `dev` / `development` → `debug`). Toute valeur autre que `production`
  /// (`staging`, `internal`, `qa`…) compte comme un build de test. Une valeur hors format est ignorée
  /// avec un avertissement `[STAMINA]` ; une valeur vide (un `--dart-define` non fourni) est ignorée
  /// en silence.
  ///
  /// `null` (défaut) : réglage de build natif (clé `StaminaEnvironment` de l'`Info.plist`, meta-data
  /// `io.getstamina.environment` du manifeste Android), sinon détection automatique (`simulator`,
  /// `debug`, `testflight`, `production`). Un build de développement ou sur simulateur ne peut pas se
  /// déclarer `production`.
  final String? environment;

  Map<String, Object?> toMap() => {
        'apiKey': apiKey,
        'endpoint': endpoint,
        'deviceUserId': deviceUserId,
        'customerUserId': customerUserId,
        'autoTrackSessions': autoTrackSessions,
        'environment': environment,
      };
}

class AttributionResult {
  const AttributionResult({
    required this.status,
    this.isAttributed,
    this.source,
    this.label,
    this.method,
    this.matchedAt,
  });

  factory AttributionResult.fromMap(Map<String, Object?> m) => AttributionResult(
        status: (m['status'] as String?) ?? 'unknown_device',
        isAttributed: m['isAttributed'] as bool?,
        source: m['source'] as String?,
        label: m['label'] as String?,
        method: m['method'] as String?,
        matchedAt: m['matchedAt'] as String?,
      );

  /// `resolved` | `pending` | `unknown_device`
  final String status;
  final bool? isAttributed;
  final String? source;
  final String? label;

  /// `deterministic` | `probabilistic` | `organic`
  final String? method;
  final String? matchedAt;
}

class TestResult {
  const TestResult(this.success, this.message);
  final bool success;
  final String message;
}

/// Pont vers RevenueCat : le SDK n'importe pas `purchases_flutter`, l'app implémente ces 4 méthodes
/// autour de `Purchases` (voir README).
abstract class StaminaPurchasesBridge {
  Future<bool> isAnonymous();
  Future<String> appUserID();
  Future<void> logIn(String appUserID);
  Future<void> setAttributes(Map<String, String> attributes);
}

class LinkRevenueCatResult {
  const LinkRevenueCatResult({
    required this.deviceUserId,
    required this.appUserId,
    required this.method,
    required this.attributeSet,
  });

  final String deviceUserId;
  final String? appUserId;

  /// `login` (RC anonyme aliasé) · `same` (déjà le même id) · `customer` (id de l'app retenu) · `attribute` (attribut seul)
  final String method;
  final bool attributeSet;
}

class Stamina {
  Stamina._();

  static StaminaFlutterPlatform get _p => StaminaFlutterPlatform.instance;

  // ── configuration ──────────────────────────────────────────────────────

  /// À appeler le plus tôt possible (`main()` après `WidgetsFlutterBinding.ensureInitialized()`).
  /// Non bloquant côté natif : l'install part en arrière-plan.
  ///
  /// `environment` : environnement du build (`staging`, `qa`, `production`…), voir
  /// [StaminaConfig.environment]. Sans lui : réglage de build natif, puis détection automatique.
  static Future<void> configure({
    String? apiKey,
    String? iosApiKey,
    String? androidApiKey,
    String? endpoint,
    String? deviceUserId,
    String? customerUserId,
    bool autoTrackSessions = true,
    String? environment,
  }) {
    final key = apiKey ?? (Platform.isIOS ? iosApiKey : androidApiKey) ?? '';
    return configureWith(StaminaConfig(
      apiKey: key,
      endpoint: endpoint,
      deviceUserId: deviceUserId,
      customerUserId: customerUserId,
      autoTrackSessions: autoTrackSessions,
      environment: environment,
    ));
  }

  static Future<void> configureWith(StaminaConfig config) => _p.configure(config.toMap());

  /// L'id anonyme à partager avec RevenueCat (`Purchases.logIn`).
  static Future<String> deviceUserId() => _p.deviceUserId();

  // ── événements ─────────────────────────────────────────────────────────

  /// Taxonomie standard normalisée, le reste part en `custom`. `revenue` (ou `price`) + `currency` pour le revenu.
  static Future<void> sendEvent(String name, {String? subtype, Map<String, Object?>? params}) =>
      _p.sendEvent(name, subtype, params);

  /// Étape d'onboarding typée. Nom STABLE en snake_case ; `step` = indice de secours (1 = première).
  /// Réservés : `completed`, `skipped`.
  static Future<void> trackOnboardingStep(String stepName, {int? step, Map<String, Object?>? params}) =>
      _p.trackOnboardingStep(stepName, step, params);

  /// Lie ton id utilisateur interne (opaque/hashé) à l'install. Retry auto au prochain configure().
  static Future<void> setCustomerUserId(String customerUserId) => _p.setCustomerUserId(customerUserId);

  // ── RevenueCat ─────────────────────────────────────────────────────────

  /// Lie l'identité STAMINA à RevenueCat, quel que soit l'état de l'app. Ne lève jamais.
  /// À appeler APRÈS `Purchases.configure`, et à rappeler après chaque `logIn` / `logOut`.
  static Future<LinkRevenueCatResult> linkRevenueCat(StaminaPurchasesBridge purchases, {bool logIn = true}) async {
    final deviceUserId = await Stamina.deviceUserId();
    var method = 'attribute';
    String? appUserId;
    try {
      final anonymous = await purchases.isAnonymous();
      if (anonymous && logIn) {
        await purchases.logIn(deviceUserId);
        method = 'login';
      }
      appUserId = await purchases.appUserID();
      if (appUserId == deviceUserId) {
        if (method != 'login') method = 'same';
      } else if (appUserId.isNotEmpty && !anonymous) {
        method = 'customer';
        await setCustomerUserId(appUserId);
      }
    } catch (e) {
      // ignore: avoid_print
      print('[STAMINA] linkRevenueCat: identité RevenueCat indisponible ($e)');
    }
    var attributeSet = false;
    try {
      await purchases.setAttributes({'stamina_device_user_id': deviceUserId});
      attributeSet = true;
    } catch (e) {
      // ignore: avoid_print
      print('[STAMINA] linkRevenueCat: setAttributes a échoué ($e)');
    }
    return LinkRevenueCatResult(deviceUserId: deviceUserId, appUserId: appUserId, method: method, attributeSet: attributeSet);
  }

  // ── ATT / identifiants ─────────────────────────────────────────────────

  /// Facultatif : prompt ATT système iOS (l'IDFA est de toute façon synchronisé seul après le consentement).
  /// `true` sur Android.
  static Future<bool> requestTrackingAuthorization() => _p.requestTrackingAuthorization();

  static Future<TrackingStatus> trackingStatus() async => TrackingStatus.fromWire(await _p.trackingStatus());

  /// Facultatif : force la relecture immédiate de l'IDFA/GAID (déjà faite au retour au premier plan).
  static Future<String?> syncAdvertisingId() => _p.syncAdvertisingId();

  // ── attribution / diagnostic ───────────────────────────────────────────

  /// Attribution résolue de cet install (cache local, sinon fetch).
  static Future<AttributionResult?> attribution() async {
    final m = await _p.attribution();
    return m == null ? null : AttributionResult.fromMap(m);
  }

  /// Force un refetch de l'attribution côté serveur.
  static Future<AttributionResult?> refreshAttribution() async {
    final m = await _p.refreshAttribution();
    return m == null ? null : AttributionResult.fromMap(m);
  }

  /// Vérification de connectivité (fonctionne même SDK désactivé).
  static Future<TestResult> sendTestEvent() async {
    final m = await _p.sendTestEvent();
    return TestResult((m['success'] as bool?) ?? false, (m['message'] as String?) ?? '');
  }

  /// Diagnostic : signaux collectés par le natif, dont `environment` (valeur résolue, celle envoyée au serveur).
  static Future<Map<String, Object?>> deviceInfo() => _p.deviceInfo();

  /// Vide la file immédiatement (remet le backoff à zéro).
  static Future<void> flush() => _p.flush();

  /// Reset complet (kill-switch et device id inclus).
  static Future<void> clearData() => _p.clearData();

  static Future<bool> get isInitialized => _p.isInitialized();

  /// true si la clé API a été rejetée (401/403) — plus rien ne part jusqu'à clearData().
  static Future<bool> get isDisabled => _p.isDisabled();

  /// Version du SDK natif sous-jacent.
  static Future<String> get nativeSdkVersion => _p.sdkVersion();
}
