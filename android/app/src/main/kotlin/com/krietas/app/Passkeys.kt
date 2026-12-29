package com.krietas.app

import android.app.Activity
import androidx.core.content.ContextCompat
import androidx.credentials.CreateCredentialResponse
import androidx.credentials.CreatePublicKeyCredentialRequest
import androidx.credentials.CreatePublicKeyCredentialResponse
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.GetPublicKeyCredentialOption
import androidx.credentials.PublicKeyCredential
import androidx.credentials.exceptions.CreateCredentialCancellationException
import androidx.credentials.exceptions.CreateCredentialException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Shows the phone's own passkey question. Options and answers are WebAuthn JSON. */
class Passkeys(private val activity: Activity) {
    private val manager by lazy { CredentialManager.create(activity) }
    private val main by lazy { ContextCompat.getMainExecutor(activity) }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "krietas/passkeys").setMethodCallHandler { call, result ->
            val options = call.arguments as? String
            try {
                when {
                    options == null -> result.error("options", null, null)
                    call.method == "use" -> use(options, result)
                    call.method == "create" -> create(options, result)
                    else -> result.notImplemented()
                }
            } catch (e: IllegalArgumentException) {
                result.error("options", e.message, null)
            }
        }
    }

    private fun use(options: String, result: MethodChannel.Result) = manager.getCredentialAsync(
        activity,
        GetCredentialRequest(listOf(GetPublicKeyCredentialOption(options))),
        null,
        main,
        object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
            override fun onResult(response: GetCredentialResponse) {
                val key = response.credential as? PublicKeyCredential
                if (key == null) result.error("credential", null, null)
                else result.success(key.authenticationResponseJson)
            }

            override fun onError(e: GetCredentialException) =
                if (e is GetCredentialCancellationException) result.success(null)
                else result.error(e.type, null, null)
        },
    )

    private fun create(options: String, result: MethodChannel.Result) = manager.createCredentialAsync(
        activity,
        CreatePublicKeyCredentialRequest(options),
        null,
        main,
        object : CredentialManagerCallback<CreateCredentialResponse, CreateCredentialException> {
            override fun onResult(response: CreateCredentialResponse) {
                val key = response as? CreatePublicKeyCredentialResponse
                if (key == null) result.error("credential", null, null)
                else result.success(key.registrationResponseJson)
            }

            override fun onError(e: CreateCredentialException) =
                if (e is CreateCredentialCancellationException) result.success(null)
                else result.error(e.type, null, null)
        },
    )
}
