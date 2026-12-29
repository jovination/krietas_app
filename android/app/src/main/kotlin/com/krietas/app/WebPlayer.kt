package com.krietas.app

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONTokener

/** Plays a post inside the app. Links in the player never lead out of it. */
class WebPlayerFactory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        (args as Map<*, *>).let { WebPlayer(context, MethodChannel(messenger, "krietas/player/$viewId"), it["page"] as String, it["script"] as String) }
}

private class WebPlayer(
    context: Context,
    private val app: MethodChannel,
    page: String,
    script: String,
) : PlatformView {
    /** The page of a post, and not one made by the app. */
    private val post = page.startsWith("https://")

    @SuppressLint("SetJavaScriptEnabled")
    private val web = WebView(context).apply {
        setBackgroundColor(Color.BLACK)
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.mediaPlaybackRequiresUserGesture = false
        settings.allowFileAccess = false
        settings.allowContentAccess = false
        webChromeClient = object : WebChromeClient() {
            override fun onReceivedTitle(view: WebView, title: String?) {
                // The page tells in its title how the video goes.
                app.invokeMethod("title", title)
            }

            override fun getDefaultVideoPoster(): Bitmap = Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888)
        }
        webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) =
                request.url.scheme != "https" || request.isForMainFrame && request.url.lastPathSegment != Uri.parse(page).lastPathSegment

            // The script runs once, however often it is asked to.
            override fun onPageCommitVisible(view: WebView, url: String) {
                if (post) view.evaluateJavascript(script, null)
            }

            override fun onPageFinished(view: WebView, url: String) {
                if (post) view.evaluateJavascript(script, null)
            }
        }
        if (post) loadUrl(page)
        else loadDataWithBaseURL("https://krietas.com/", page, "text/html", "utf-8", null)
    }

    init {
        app.setMethodCallHandler { call, result ->
            web.evaluateJavascript(call.arguments as String) {
                result.success(JSONTokener(it).nextValue() as? String)
            }
        }
    }

    override fun getView() = web

    override fun dispose() {
        app.setMethodCallHandler(null)
        web.stopLoading()
        web.destroy()
    }
}
