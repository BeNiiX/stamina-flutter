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

Avec Swift Package Manager (recommandé, `flutter config --enable-swift-package-manager`), StaminaKit est
récupéré tout seul depuis GitHub. Avec CocoaPods, ajouter la ligne ci-dessous : le dépôt central CocoaPods
(trunk) n'accepte plus de nouveaux pods depuis le 02/12/2026, StaminaKit n'y sera donc jamais publié.
Côté Android, le dépôt JitPack (Maven Central à venir) :

```ruby
# ios/Podfile — uniquement si vous utilisez CocoaPods (inutile avec Swift Package Manager)
pod 'StaminaKit', :git => 'https://github.com/BeNiiX/stamina-ios.git', :tag => 'v1.2.0'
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

### Environnement : garder les builds de test hors des chiffres

Le SDK envoie l'environnement du build avec l'install, chaque lot d'événements et chaque `identify` ; le
dashboard ne compte que `production`. Sans rien régler, il est détecté par le natif : `simulator`, `debug`,
`testflight` (iOS), sinon `production`.

**Une piste de test du Play Store (interne, fermée, ouverte) est un build release signé par Google : rien ne
la distingue de la production sur l'appareil.** Pour la sortir des chiffres, comme un build de recette,
déclarez l'environnement. Trois niveaux, par priorité décroissante :

1. Dans le code Dart, avec votre propre variable :

```dart
// flutter build apk --dart-define=APP_ENV=staging   (non fourni : chaîne vide, ignorée en silence)
await Stamina.configure(iosApiKey: '…', androidApiKey: '…', environment: const String.fromEnvironment('APP_ENV'));
```

2. Dans le build natif, sans toucher au code Dart :

```kotlin
// android/app/build.gradle.kts — par buildType ou par flavor
android {
    defaultConfig { manifestPlaceholders["staminaEnvironment"] = "production" }
    buildTypes { getByName("debug") { manifestPlaceholders["staminaEnvironment"] = "debug" } }
    productFlavors { create("internal") { manifestPlaceholders["staminaEnvironment"] = "internal" } }
}
```

```xml
<!-- android/app/src/main/AndroidManifest.xml, dans <application> -->
<meta-data android:name="io.getstamina.environment" android:value="${staminaEnvironment}" />
```

```xml
<!-- ios/Runner/Info.plist ; STAMINA_ENVIRONMENT défini par configuration dans un .xcconfig -->
<key>StaminaEnvironment</key>
<string>$(STAMINA_ENVIRONMENT)</string>
```

3. Sinon, la détection automatique.

Valeur : un jeton `[a-z0-9_-]`, 32 caractères au plus, après retrait des espaces et passage en minuscules.
`prod` vaut `production`, `dev` et `development` valent `debug`. Toute autre valeur (`staging`, `internal`,
`qa`…) compte comme un build de test. Une valeur hors format est ignorée avec un avertissement `[STAMINA]` ;
une valeur vide ou une variable de build non résolue (`$(…)`, `${…}`) est ignorée en silence. Dans les deux
cas le SDK passe au niveau suivant.

Garde-fou : un build de développement ou sur simulateur ne peut pas se déclarer `production` : la valeur est
ignorée avec un avertissement et le SDK passe au niveau suivant (au bout, la valeur détectée `debug` ou
`simulator`). `(await Stamina.deviceInfo())['environment']` donne la valeur
retenue. La couche Dart transmet la valeur telle quelle : ces règles sont appliquées par StaminaKit et
stamina-android.

## API

| Méthode | Rôle |
|---|---|
| `configure(iosApiKey:, androidApiKey:, …)` / `configureWith(StaminaConfig)` | Init (non bloquante côté natif) ; `environment:` facultatif |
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
flutter analyze && flutter test                    # 12 tests Dart : mapping du canal, environment (spec §13), linkRevenueCat (spec §9)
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
