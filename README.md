# stamina_flutter — SDK d'attribution STAMINA pour Flutter

Fine couche Dart au-dessus des SDK natifs **StaminaKit** (iOS) et **stamina-android** : install
attribué (Apple Search Ads via AdServices, Install Referrer, liens de tracking via matching), IDFA après
le consentement ATT, GAID, sessions, revenu par source d'acquisition. Rien à brancher côté app.
Même comportement que les SDK STAMINA iOS, Android et React Native (spécification et suite de conformité communes).

## Installation

```yaml
dependencies:
  stamina_flutter: ^1.0.0
```

iOS 15+ (CocoaPods ou Swift Package Manager — le plugin déclare `StaminaKit`), Android minSdk 24
(dépendance `stamina-android`). Pour afficher le prompt ATT via le SDK, ajouter
`NSUserTrackingUsageDescription` dans `Info.plist`.

Tant que les SDK natifs ne sont pas sur CocoaPods trunk / Maven Central (voir CHANGELOG) :

```ruby
# ios/Podfile — uniquement si vous utilisez CocoaPods (inutile avec Swift Package Manager)
pod 'StaminaKit', :git => 'https://github.com/BeNiiX/stamina-ios.git', :tag => 'v1.0.0'
```

```kotlin
// android/settings.gradle.kts (ou build.gradle.kts racine) : dépôt JitPack
dependencyResolutionManagement { repositories { maven("https://jitpack.io") } }
```

## Usage

```dart
import 'package:stamina_flutter/stamina_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Stamina.configure(iosApiKey: 'stam_ios_live_…', androidApiKey: 'stam_android_live_…');
  runApp(const MyApp());
}

await Stamina.sendEvent('login');
await Stamina.sendEvent('purchase', params: {'revenue': 9.99, 'currency': 'EUR'});
await Stamina.sendEvent('custom', subtype: 'level_complete', params: {'level': 5});
await Stamina.trackOnboardingStep('choose_goal', step: 2);   // nom STABLE en snake_case
final attribution = await Stamina.attribution();
```

### RevenueCat (obligatoire pour le revenu)

Le plugin n'importe pas `purchases_flutter` : passez-lui un pont de 4 méthodes autour de `Purchases`,
**après** `Purchases.configure`, et à chaque `logIn` / `logOut` de l'app :

```dart
import 'package:purchases_flutter/purchases_flutter.dart';

class RevenueCatBridge implements StaminaPurchasesBridge {
  @override Future<bool> isAnonymous() => Purchases.isAnonymous;
  @override Future<String> appUserID() => Purchases.appUserID;
  @override Future<void> logIn(String id) async => Purchases.logIn(id);
  @override Future<void> setAttributes(Map<String, String> a) => Purchases.setAttributes(a);
}

await Stamina.linkRevenueCat(RevenueCatBridge());
```

### ATT / IDFA / GAID : rien à faire

Quel que soit le code qui affiche le prompt ATT, le SDK natif relit le statut au retour au premier plan
et rattache l'IDFA à l'install dès qu'il est autorisé, une seule fois. Le GAID part avec l'install.
`Stamina.requestTrackingAuthorization()` et `Stamina.syncAdvertisingId()` existent, facultatifs.

## API

| Méthode | Rôle |
|---|---|
| `configure(iosApiKey:, androidApiKey:, …)` / `configureWith(StaminaConfig)` | Init (non bloquante côté natif) |
| `deviceUserId()` | Id anonyme persisté (à partager avec RevenueCat) |
| `sendEvent(name, subtype:, params:)` | Événement ; `revenue`/`price` + `currency` pour le revenu |
| `trackOnboardingStep(step, step:, params:)` | Étape d'onboarding typée |
| `setCustomerUserId(id)` | Id interne (opaque/hashé), retry automatique |
| `linkRevenueCat(bridge)` | Identité partagée RevenueCat |
| `attribution()` / `refreshAttribution()` | Attribution de l'install |
| `requestTrackingAuthorization()` / `trackingStatus()` / `syncAdvertisingId()` | ATT (facultatif) |
| `sendTestEvent()` / `deviceInfo()` / `nativeSdkVersion` | Diagnostic |
| `flush()` / `clearData()` | File, reset complet |
| `isInitialized` / `isDisabled` | État (kill-switch si la clé est rejetée) |

`extras.sdk_platform` vaut `flutter` dans l'install (le natif porte `sdk_version`).

## Développement

```bash
flutter analyze && flutter test                    # 8 tests Dart : mapping du canal, linkRevenueCat (spec §9)
node ../stamina-sdk-conformance/server.js &        # serveur mock
cd example && flutter build ios --simulator --no-codesign   # StaminaKit via `pod … :path` tant que non publié
xcrun simctl install booted build/ios/iphonesimulator/Runner.app && xcrun simctl launch booted io.getstamina.staminaFlutterExample
curl -s localhost:4999/__calls                     # install (sdk_platform flutter) + session_start
```

L'exemple pointe par défaut sur le serveur de conformité (`127.0.0.1:4999` iOS, `10.0.2.2:4999` Android),
`--dart-define=STAMINA_ENDPOINT=` pour l'API réelle. `example/ios/Podfile` prend StaminaKit depuis
GitHub (tag) et `example/android` depuis JitPack ; pour tester une version locale des natifs :
`pod 'StaminaKit', :path => '../../../stamina-ios'` et `./gradlew publishToMavenLocal` dans
`stamina-android/` (`mavenLocal()` est déjà déclaré). Si le projet vit dans un dossier synchronisé
iCloud (`~/Desktop`), compiler depuis une copie ailleurs : codesign refuse les attributs
`com.apple.fileprovider` (« detritus not allowed »).

Les comportements (file, sessions, kill-switch, migration de stockage) sont ceux des SDK natifs, couverts
par leur suite de conformité (14/14 chacun).

## Licence

MIT — voir `LICENSE`.
