package com.krietas.app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** The sign-in, sealed with a key that never leaves the Android Keystore. */
class Secrets(context: Context) {
    private val saved = context.getSharedPreferences("session", Context.MODE_PRIVATE)

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "krietas/secrets").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> result.success(read())
                    "write" -> {
                        write(call.arguments as String)
                        result.success(null)
                    }
                    "delete" -> {
                        saved.edit().clear().commit()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: GeneralSecurityException) {
                result.error("secrets", e.message, null)
            }
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(NAME, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(NAME, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build(),
            )
            generateKey()
        }
    }

    private fun write(text: String) {
        val cipher = Cipher.getInstance(MODE).apply { init(Cipher.ENCRYPT_MODE, key()) }
        val sealed = cipher.iv + cipher.doFinal(text.toByteArray())
        saved.edit().putString(NAME, Base64.encodeToString(sealed, Base64.NO_WRAP)).commit()
    }

    /** A copy restored to another phone has no key. That is the same as signed out. */
    private fun read(): String? {
        val sealed = Base64.decode(saved.getString(NAME, null) ?: return null, Base64.NO_WRAP)
        return try {
            val cipher = Cipher.getInstance(MODE)
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, sealed, 0, IV))
            String(cipher.doFinal(sealed, IV, sealed.size - IV))
        } catch (_: GeneralSecurityException) {
            saved.edit().clear().commit()
            null
        }
    }

    private companion object {
        const val NAME = "krietas-session"
        const val MODE = "AES/GCM/NoPadding"
        const val IV = 12
    }
}
