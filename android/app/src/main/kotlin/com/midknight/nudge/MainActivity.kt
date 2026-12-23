package com.midknight.nudge

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null
    private var pendingAuthResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            window.statusBarColor = Color.TRANSPARENT
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }
        captureWidgetAction(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = captureWidgetAction(intent)
        if (action != null) {
            widgetChannel?.invokeMethod("onWidgetAction", action)
        }
    }

    private fun captureWidgetAction(intent: Intent?): String? {
        val action = intent?.getStringExtra(NudgeWidgetStore.EXTRA_WIDGET_ACTION)
        if (!action.isNullOrBlank()) {
            pendingWidgetAction = action
            intent.removeExtra(NudgeWidgetStore.EXTRA_WIDGET_ACTION)
            return action
        }
        return null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, APP_UPDATE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledVersion" -> {
                    try {
                        val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        result.success(packageInfo.versionName ?: "")
                    } catch (e: Exception) {
                        result.error("VERSION_ERROR", e.message, null)
                    }
                }
                "canRequestPackageInstalls" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        packageManager.canRequestPackageInstalls()
                    } else {
                        true
                    }
                    result.success(allowed)
                }
                "openInstallUnknownAppsSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, BIOMETRIC_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkCapability" -> result.success(checkBiometricCapability())
                "authenticate" -> {
                    val title = call.argument<String>("title") ?: "Unlock Nudge"
                    val subtitle = call.argument<String>("subtitle") ?: ""
                    val negativeText = call.argument<String>("negativeButtonText") ?: "Cancel"
                    val requireConfirmation = call.argument<Boolean>("requireConfirmation") ?: false
                    startBiometricPrompt(title, subtitle, negativeText, requireConfirmation, result)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, FILES_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFile" -> {
                    val path = call.argument<String>("path")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    val title = call.argument<String>("title") ?: "Nudge"
                    if (path.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        result.success(shareExportedFile(path, mimeType, title))
                    }
                }
                else -> result.notImplemented()
            }
        }

        val widgets = MethodChannel(messenger, HOME_WIDGETS_CHANNEL)
        widgetChannel = widgets
        widgets.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    val payload = call.argument<String>("payloadJson") ?: "{}"
                    NudgeWidgetStore.savePayload(applicationContext, payload)
                    result.success(true)
                }
                "clearWidgets" -> {
                    NudgeWidgetStore.clearPayload(applicationContext)
                    result.success(true)
                }
                "requestPinWidget" -> {
                    val kind = call.argument<String>("kind") ?: ""
                    result.success(NudgeWidgetStore.requestPin(applicationContext, kind))
                }
                "consumePendingAction" -> {
                    val action = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun allowedAuthenticatorsMask(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            BiometricManager.Authenticators.BIOMETRIC_STRONG or
                BiometricManager.Authenticators.BIOMETRIC_WEAK or
                BiometricManager.Authenticators.DEVICE_CREDENTIAL
        } else {
            BiometricManager.Authenticators.BIOMETRIC_WEAK
        }
    }

    private fun checkBiometricCapability(): Map<String, Any> {
        val biometricManager = BiometricManager.from(this)
        val authenticators = allowedAuthenticatorsMask()
        val status = biometricManager.canAuthenticate(authenticators)
        val hasDeviceCredential = try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.isDeviceSecure
        } catch (_: Exception) {
            false
        }
        val hasFace = packageManager.hasSystemFeature(PackageManager.FEATURE_FACE)
        val hasFingerprint = packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        val isEnrolled = status == BiometricManager.BIOMETRIC_SUCCESS ||
            (Build.VERSION.SDK_INT < Build.VERSION_CODES.R && hasDeviceCredential)
        return mapOf(
            "isAvailable" to (status != BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE || hasDeviceCredential),
            "isEnrolled" to isEnrolled,
            "hasFace" to hasFace,
            "hasFingerprint" to hasFingerprint,
            "hasDeviceCredential" to hasDeviceCredential
        )
    }

    private fun startBiometricPrompt(
        title: String,
        subtitle: String,
        negativeButtonText: String,
        requireConfirmation: Boolean,
        result: MethodChannel.Result
    ) {
        if (pendingAuthResult != null) {
            result.success(mapOf("status" to "canceled"))
            return
        }
        pendingAuthResult = result

        fun complete(status: String, message: String? = null) {
            val active = pendingAuthResult ?: return
            pendingAuthResult = null
            val payload = mutableMapOf<String, Any>("status" to status)
            if (message != null) {
                payload["message"] = message
            }
            active.success(payload)
        }

        val executor = ContextCompat.getMainExecutor(this)
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult) {
                complete("authenticated")
            }

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                val mapped = when (errorCode) {
                    BiometricPrompt.ERROR_USER_CANCELED,
                    BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                    BiometricPrompt.ERROR_CANCELED -> "canceled"
                    BiometricPrompt.ERROR_NO_BIOMETRICS,
                    BiometricPrompt.ERROR_NO_DEVICE_CREDENTIAL -> "not_enrolled"
                    BiometricPrompt.ERROR_HW_NOT_PRESENT,
                    BiometricPrompt.ERROR_HW_UNAVAILABLE -> "unavailable"
                    BiometricPrompt.ERROR_LOCKOUT,
                    BiometricPrompt.ERROR_LOCKOUT_PERMANENT -> "lockout"
                    else -> "error"
                }
                complete(mapped, errString.toString())
            }

            override fun onAuthenticationFailed() {
                // Keep prompt open for retry / fingerprint / PIN fallback.
            }
        }

        try {
            val prompt = BiometricPrompt(this, executor, callback)
            val builder = BiometricPrompt.PromptInfo.Builder()
                .setTitle(title)
                .setSubtitle(subtitle)
                .setConfirmationRequired(requireConfirmation)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setAllowedAuthenticators(allowedAuthenticatorsMask())
            } else {
                builder.setNegativeButtonText(negativeButtonText)
            }
            prompt.authenticate(builder.build())
        } catch (e: Exception) {
            complete("error", e.message)
        }
    }

    private fun shareExportedFile(path: String, mimeType: String, title: String): Boolean {
        return try {
            val exportsDir = File(cacheDir, "exports").canonicalFile
            val target = File(path).canonicalFile
            val prefix = exportsDir.path + File.separator
            if (!target.exists() || !target.path.startsWith(prefix)) {
                return false
            }
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                target
            )
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, title)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(shareIntent, title))
            true
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        private const val APP_UPDATE_CHANNEL = "com.midknight.nudge/app_update"
        private const val BIOMETRIC_CHANNEL = "com.midknight.nudge/biometric_lock"
        private const val FILES_CHANNEL = "com.midknight.nudge/files"
        private const val HOME_WIDGETS_CHANNEL = "com.midknight.nudge/home_widgets"
    }
}
