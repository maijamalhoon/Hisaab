package app.hisaab.hisaab

import android.os.Bundle
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pendingAuth: MethodChannel.Result? = null
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.hisaab/biometrics")
            .setMethodCallHandler { call, result ->
                val strong = BiometricManager.Authenticators.BIOMETRIC_STRONG
                val identity = call.argument<String>("identity") ?: ""
                val alias = "hisaab_bio_" + MessageDigest.getInstance("SHA-256").digest(identity.toByteArray()).joinToString("") { "%02x".format(it) }
                when (call.method) {
                    "prepare" -> {
                        try {
                            val spec = KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                                .setKeySize(256)
                                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                                .setUserAuthenticationRequired(true)
                                .setInvalidatedByBiometricEnrollment(true)
                            if (Build.VERSION.SDK_INT >= 30) spec.setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
                            else spec.setUserAuthenticationValidityDurationSeconds(-1)
                            KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply { init(spec.build()); generateKey() }
                            result.success(null)
                        } catch (_: Exception) { result.error("unavailable", "Secure biometric setup is unavailable", null) }
                    }
                    "available" -> result.success(BiometricManager.from(this).canAuthenticate(strong) == BiometricManager.BIOMETRIC_SUCCESS)
                    "authenticate" -> {
                        if (pendingAuth != null) {
                            result.error("busy", "Authentication already in progress", null)
                        } else {
                            pendingAuth = result
                            val prompt = BiometricPrompt(this, ContextCompat.getMainExecutor(this),
                                object : BiometricPrompt.AuthenticationCallback() {
                                    override fun onAuthenticationSucceeded(value: BiometricPrompt.AuthenticationResult) {
                                        try {
                                            val authorized = value.cryptoObject?.cipher?.doFinal(byteArrayOf(1)) != null
                                            pendingAuth?.success(authorized)
                                        } catch (_: Exception) {
                                            pendingAuth?.success(false)
                                        }
                                        pendingAuth = null
                                    }
                                    override fun onAuthenticationError(code: Int, message: CharSequence) {
                                        pendingAuth?.success(false)
                                        pendingAuth = null
                                    }
                                })
                            val info = BiometricPrompt.PromptInfo.Builder()
                                .setTitle("Unlock Hisaab")
                                .setSubtitle("Use your enrolled secure biometric")
                                .setAllowedAuthenticators(strong)
                                .setConfirmationRequired(true)
                                .setNegativeButtonText("Use app PIN")
                                .build()
                            try {
                                val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                                val key = keyStore.getKey(alias, null) as SecretKey
                                val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key) }
                                prompt.authenticate(info, BiometricPrompt.CryptoObject(cipher))
                            } catch (_: Exception) {
                                pendingAuth?.success(false)
                                pendingAuth = null
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
