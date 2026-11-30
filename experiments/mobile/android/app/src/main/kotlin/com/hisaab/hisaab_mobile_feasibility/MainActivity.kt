package com.hisaab.hisaab_mobile_feasibility

import android.app.ActivityManager
import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyProperties
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.hisaab.feasibility/device"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "probeDeviceAndKeystore" -> result.success(probeDeviceAndKeystore())
                    else -> result.notImplemented()
                }
            }
    }

    private fun probeDeviceAndKeystore(): Map<String, Any?> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)

        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val hasFingerprintFeature = packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        val hasStrongBoxFeature = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageManager.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)
        } else {
            false
        }

        val keystoreAlias = "hisaab_feasibility_aes_probe"
        var keystoreRoundTripOk = false
        var insideSecureHardware: Boolean? = null
        var securityLevel: Int? = null
        var keystoreError: String? = null

        try {
            val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            if (ks.containsAlias(keystoreAlias)) {
                ks.deleteEntry(keystoreAlias)
            }
            val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            val spec = KeyGenParameterSpec.Builder(
                keystoreAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
            keyGenerator.init(spec)
            val secretKey = keyGenerator.generateKey()

            val factory = SecretKeyFactory.getInstance(secretKey.algorithm, "AndroidKeyStore")
            val keyInfo = factory.getKeySpec(secretKey, KeyInfo::class.java) as KeyInfo
            @Suppress("DEPRECATION")
            insideSecureHardware = keyInfo.isInsideSecureHardware
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                securityLevel = keyInfo.securityLevel
            }

            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, secretKey)
            val iv = cipher.iv
            val sample = "hisaab-keystore-probe".toByteArray(Charsets.UTF_8)
            val encrypted = cipher.doFinal(sample)

            val decryptCipher = Cipher.getInstance("AES/GCM/NoPadding")
            decryptCipher.init(
                Cipher.DECRYPT_MODE,
                ks.getKey(keystoreAlias, null) as SecretKey,
                javax.crypto.spec.GCMParameterSpec(128, iv)
            )
            val decrypted = decryptCipher.doFinal(encrypted)
            keystoreRoundTripOk = decrypted.contentEquals(sample)
            ks.deleteEntry(keystoreAlias)
        } catch (t: Throwable) {
            keystoreError = t.toString()
        }

        return mapOf(
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "sdkInt" to Build.VERSION.SDK_INT,
            "release" to Build.VERSION.RELEASE,
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            "totalMemBytes" to memInfo.totalMem,
            "isDeviceSecure" to km.isDeviceSecure,
            "hasFingerprintFeature" to hasFingerprintFeature,
            "hasStrongBoxFeature" to hasStrongBoxFeature,
            "keystoreRoundTripOk" to keystoreRoundTripOk,
            "insideSecureHardware" to insideSecureHardware,
            "securityLevel" to securityLevel,
            "keystoreError" to keystoreError
        )
    }
}
