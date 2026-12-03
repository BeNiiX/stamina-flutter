// Pont Flutter → StaminaKit. Aucune logique : chaque méthode du canal appelle son homonyme du SDK natif.
import Flutter
import UIKit
import StaminaKit

public class StaminaFlutterPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "io.getstamina/stamina", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(StaminaFlutterPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let str: (String) -> String? = { key in
            guard let v = args[key] as? String, !v.isEmpty else { return nil }
            return v
        }
        let params = args["params"] as? [String: Any]

        // FlutterResult doit être appelé sur le thread principal.
        func reply(_ work: @escaping () async -> Any?) {
            Task { @MainActor in result(await work()) }
        }

        switch call.method {
        case "configure":
            var config = StaminaConfig(
                apiKey: str("apiKey") ?? "",
                endpoint: str("endpoint"),
                deviceUserId: str("deviceUserId"),
                customerUserId: str("customerUserId"),
                autoTrackSessions: (args["autoTrackSessions"] as? Bool) ?? true,
                // Transmis tel quel (même vide) : normalisation, alias, garde-fou et repli sur la clé
                // `StaminaEnvironment` de l'Info.plist puis la détection sont faits par StaminaKit.
                environment: args["environment"] as? String
            )
            config.sdkPlatform = "flutter"
            Stamina.configure(config)
            result(nil)
        case "sendEvent":
            Stamina.sendEvent(str("name") ?? "", subtype: str("subtype"), params: params)
            result(nil)
        case "trackOnboardingStep":
            Stamina.trackOnboardingStep(str("stepName") ?? "", step: (args["step"] as? NSNumber)?.intValue, params: params)
            result(nil)
        case "setCustomerUserId":
            if let id = str("customerUserId") { Stamina.setCustomerUserId(id) }
            result(nil)
        case "deviceUserId":
            reply { await Stamina.deviceUserId() }
        case "attribution":
            reply { Self.dict(await Stamina.attribution()) }
        case "refreshAttribution":
            reply { Self.dict(await Stamina.refreshAttribution()) }
        case "requestTrackingAuthorization":
            reply { await Stamina.requestTrackingAuthorization() }
        case "trackingStatus":
            reply { await Stamina.trackingStatus.rawValue }
        case "syncAdvertisingId":
            reply { await Stamina.syncAdvertisingId() }
        case "sendTestEvent":
            reply {
                let r = await Stamina.sendTestEvent()
                return ["success": r.success, "message": r.message]
            }
        case "deviceInfo":
            reply { await Stamina.deviceInfo() }
        case "flush":
            reply { await Stamina.flush(); return nil }
        case "clearData":
            reply { await Stamina.clearData(); return nil }
        case "isInitialized":
            reply { await Stamina.isInitialized }
        case "isDisabled":
            reply { await Stamina.isDisabled }
        case "sdkVersion":
            result(staminaSDKVersion)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func dict(_ a: AttributionResult?) -> [String: Any]? {
        guard let a else { return nil }
        var d: [String: Any] = ["status": a.status]
        if let v = a.isAttributed { d["isAttributed"] = v }
        if let v = a.source { d["source"] = v }
        if let v = a.label { d["label"] = v }
        if let v = a.method { d["method"] = v }
        if let v = a.matchedAt { d["matchedAt"] = v }
        return d
    }
}
