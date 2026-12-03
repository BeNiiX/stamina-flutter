// Pont Flutter → stamina-android. Aucune logique : chaque méthode du canal appelle son homonyme du SDK natif.
package io.getstamina.stamina_flutter

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.getstamina.sdk.AttributionResult
import io.getstamina.sdk.Stamina
import io.getstamina.sdk.StaminaConfig
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class StaminaFlutterPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "io.getstamina/stamina")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        scope.cancel()
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    }

    @Suppress("UNCHECKED_CAST")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        fun str(key: String): String? = call.argument<String>(key)?.takeIf { it.isNotEmpty() }
        val params = call.argument<Map<String, Any?>>("params")
        // Les suspend s'exécutent hors du thread principal côté SDK ; la réponse revient sur Main.
        fun reply(block: suspend () -> Any?) { scope.launch { result.success(runCatching { block() }.getOrNull()) } }

        when (call.method) {
            "configure" -> {
                Stamina.configure(context, StaminaConfig(
                    apiKey = str("apiKey") ?: "",
                    endpoint = str("endpoint"),
                    deviceUserId = str("deviceUserId"),
                    customerUserId = str("customerUserId"),
                    autoTrackSessions = call.argument<Boolean>("autoTrackSessions") ?: true,
                    sdkPlatform = "flutter",
                    // Transmis tel quel (même vide) : normalisation, alias, garde-fou et repli sur la
                    // meta-data `io.getstamina.environment` puis la détection sont faits par stamina-android.
                    environment = call.argument<String>("environment"),
                ))
                result.success(null)
            }
            "sendEvent" -> { Stamina.sendEvent(str("name") ?: "", str("subtype"), params); result.success(null) }
            "trackOnboardingStep" -> { Stamina.trackOnboardingStep(str("stepName") ?: "", call.argument<Int>("step"), params); result.success(null) }
            "setCustomerUserId" -> { str("customerUserId")?.let { Stamina.setCustomerUserId(it) }; result.success(null) }
            "deviceUserId" -> reply { Stamina.deviceUserId() }
            "attribution" -> reply { Stamina.attribution()?.toMap() }
            "refreshAttribution" -> reply { Stamina.refreshAttribution()?.toMap() }
            "requestTrackingAuthorization" -> reply { Stamina.requestTrackingAuthorization() }
            "trackingStatus" -> result.success(Stamina.trackingStatus.wire)
            "syncAdvertisingId" -> reply { Stamina.syncAdvertisingId() }
            "sendTestEvent" -> reply { val r = Stamina.sendTestEvent(); mapOf("success" to r.success, "message" to r.message) }
            "deviceInfo" -> reply { Stamina.deviceInfo() }
            "flush" -> reply { Stamina.flush(); null }
            "clearData" -> reply { Stamina.clearData(); null }
            "isInitialized" -> result.success(Stamina.isInitialized)
            "isDisabled" -> result.success(Stamina.isDisabled)
            "sdkVersion" -> result.success(Stamina.SDK_VERSION)
            else -> result.notImplemented()
        }
    }

    private fun AttributionResult.toMap(): Map<String, Any?> = buildMap {
        put("status", status)
        isAttributed?.let { put("isAttributed", it) }
        source?.let { put("source", it) }
        label?.let { put("label", it) }
        method?.let { put("method", it) }
        matchedAt?.let { put("matchedAt", it) }
    }
}
