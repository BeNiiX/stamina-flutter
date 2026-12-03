## 1.1.0 — 2026-11-06

- `extras.environment` envoyé avec l'install, via StaminaKit 1.2 et stamina-android 1.1 : le dashboard ne
  compte que la production.
- Environnement du build déclarable (spécification §13), pour sortir aussi les builds de recette, TestFlight
  et les pistes de test du Play Store :
  - option `environment` de `Stamina.configure(…)` et de `StaminaConfig` (ex. un `--dart-define`) ;
  - sinon réglage de build natif : clé `StaminaEnvironment` de l'`Info.plist` (iOS), meta-data
    `io.getstamina.environment` du manifeste (Android) ;
  - sinon détection automatique (inchangée).
- La valeur est transmise telle quelle aux SDK natifs, qui portent la normalisation (minuscules, alias `prod`,
  `dev`, `development`), le rejet des valeurs hors format (avertissement `[STAMINA]` ; valeur vide ou variable
  de build non résolue : ignorée en silence) et le garde-fou (un build de
  développement ou sur simulateur ne peut pas se déclarer `production`).
- `environment` part au premier niveau de chaque `POST /v1/sdk/events` et `POST /v1/sdk/identify`, en plus de
  l'install. `deviceInfo()` renvoie la valeur résolue.
- Dépendances natives : StaminaKit ≥ 1.2.0 (SPM `from: "1.2.0"`, podspec `~> 1.2`) et stamina-android 1.1.0,
  qui portent l'option `environment`.

## 1.0.0 — 2026-09-21

- Première version : pont vers StaminaKit (iOS) et stamina-android — configure, événements, onboarding,
  RevenueCat (pont sans dépendance), attribution, ATT/IDFA/GAID automatiques, diagnostic.
- Dépendances natives : StaminaKit via SPM (GitHub) ou CocoaPods (`:git` + tag tant que trunk n'est pas
  publié) ; stamina-android via JitPack (`com.github.BeNiiX:stamina-android:v1.0.0`, Maven Central à venir).
