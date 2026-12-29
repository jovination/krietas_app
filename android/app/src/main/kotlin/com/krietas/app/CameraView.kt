package com.krietas.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.RectF
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CameraMetadata
import android.hardware.camera2.CaptureFailure
import android.hardware.camera2.CaptureRequest
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.util.Size
import android.view.Surface
import android.view.TextureView
import android.view.View
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayOutputStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

class CameraViewFactory(private val activity: Activity, private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    val requestCode = 7623
    private val waiting = mutableListOf<(Boolean) -> Unit>()

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        CameraView(activity, MethodChannel(messenger, "krietas/camera/$viewId"), ::allow)

    private fun allow(then: (Boolean) -> Unit) {
        if (activity.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            then(true)
            return
        }
        waiting += then
        if (waiting.size == 1) activity.requestPermissions(arrayOf(Manifest.permission.CAMERA), requestCode)
    }

    fun answered() {
        val granted = activity.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        val all = waiting.toList()
        waiting.clear()
        all.forEach { it(granted) }
    }
}

/** The back camera behind the scan frame. Nothing is written to storage. */
class CameraView(
    private val activity: Activity,
    private val app: MethodChannel,
    private val allow: ((Boolean) -> Unit) -> Unit,
) : PlatformView, TextureView.SurfaceTextureListener {
    private val texture = TextureView(activity)
    private val main = Handler(Looper.getMainLooper())
    private val thread = HandlerThread("krietas-camera").apply { start() }
    private val work = Handler(thread.looper)
    private val manager = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private var device: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var reader: ImageReader? = null
    private var preview = Size(4, 3)
    private var sensor = 90
    private var allowed = false
    private var opening = false
    @Volatile private var gone = false
    private var taking: Pair<MethodChannel.Result, List<Double>>? = null

    init {
        texture.surfaceTextureListener = this
        app.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    result.success(null)
                    allow { granted ->
                        if (gone) return@allow
                        allowed = granted
                        if (granted) open() else tell("denied")
                    }
                }
                "capture" -> capture((call.arguments as List<*>).map { (it as Number).toDouble() }, result)
                else -> result.notImplemented()
            }
        }
    }

    override fun getView(): View = texture

    private fun tell(what: String) = main.post { if (!gone) app.invokeMethod(what, null) }

    @SuppressLint("MissingPermission")
    private fun open() {
        if (gone || !allowed || opening || !texture.isAvailable) return
        opening = true
        try {
            val ids = manager.cameraIdList
            val id = ids.firstOrNull {
                manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) ==
                    CameraMetadata.LENS_FACING_BACK
            } ?: ids.firstOrNull()
            if (id == null) {
                tell("missing")
                return
            }
            val traits = manager.getCameraCharacteristics(id)
            sensor = traits.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
            val sizes = traits.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)!!
            // The same shape for both, so the photo shows what the screen showed.
            preview = pick(sizes.getOutputSizes(SurfaceTexture::class.java), 1440)
            val photo = pick(sizes.getOutputSizes(ImageFormat.JPEG), 4200)
            reader = ImageReader.newInstance(photo.width, photo.height, ImageFormat.JPEG, 2).apply {
                setOnImageAvailableListener({ source ->
                    val bytes = source.acquireLatestImage()?.use {
                        val buffer = it.planes[0].buffer
                        ByteArray(buffer.remaining()).also(buffer::get)
                    }
                    taken(bytes)
                }, work)
            }
            fit()
            manager.openCamera(id, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    if (gone) return camera.close()
                    device = camera
                    show(camera)
                }

                override fun onDisconnected(camera: CameraDevice) = fail(camera)
                override fun onError(camera: CameraDevice, error: Int) = fail(camera)
            }, work)
        } catch (_: Exception) {
            tell("missing")
        }
    }

    private fun fail(camera: CameraDevice) {
        camera.close()
        if (device === camera) device = null
        session = null
        taken(null)
        tell("missing")
    }

    /** The largest 4:3 size that is not wider than [most]. */
    private fun pick(sizes: Array<Size>, most: Int): Size {
        val fitting = sizes.filter { max(it.width, it.height) <= most }.ifEmpty { sizes.toList() }
        return fitting.filter { abs(it.width * 3 - it.height * 4) <= 16 }.ifEmpty { fitting }
            .maxBy { it.width.toLong() * it.height }
    }

    private fun show(camera: CameraDevice) {
        try {
            val picture = texture.surfaceTexture ?: return
            picture.setDefaultBufferSize(preview.width, preview.height)
            val screen = Surface(picture)
            @Suppress("DEPRECATION")
            camera.createCaptureSession(listOf(screen, reader!!.surface), object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(made: CameraCaptureSession) {
                    if (gone) return
                    session = made
                    try {
                        val live = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
                        live.addTarget(screen)
                        focus(live)
                        made.setRepeatingRequest(live.build(), null, work)
                        tell("ready")
                    } catch (_: Exception) {
                        tell("missing")
                    }
                }

                override fun onConfigureFailed(made: CameraCaptureSession) { tell("missing") }
            }, work)
        } catch (_: Exception) {
            tell("missing")
        }
    }

    private fun focus(request: CaptureRequest.Builder) {
        val modes = manager.getCameraCharacteristics(device!!.id)
            .get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES) ?: return
        if (CameraMetadata.CONTROL_AF_MODE_CONTINUOUS_PICTURE in modes) {
            request.set(CaptureRequest.CONTROL_AF_MODE, CameraMetadata.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        }
    }

    /** Fills the view without stretching: the edges that don't fit are cut. */
    private fun fit() {
        val w = texture.width.toFloat()
        val h = texture.height.toFloat()
        if (w == 0f || h == 0f) return
        val upright = sensor % 180 != 0
        val matrix = Matrix()
        @Suppress("DEPRECATION")
        val turn = activity.windowManager.defaultDisplay.rotation
        val pw = (if (upright) preview.height else preview.width).toFloat()
        val ph = (if (upright) preview.width else preview.height).toFloat()
        if (turn == Surface.ROTATION_90 || turn == Surface.ROTATION_270) {
            // Tablets that are made to lie down.
            val view = RectF(0f, 0f, w, h)
            val buffer = RectF(0f, 0f, pw, ph)
            buffer.offset(view.centerX() - buffer.centerX(), view.centerY() - buffer.centerY())
            matrix.setRectToRect(view, buffer, Matrix.ScaleToFit.FILL)
            val scale = max(h / pw, w / ph)
            matrix.postScale(scale, scale, view.centerX(), view.centerY())
            matrix.postRotate(90f * (turn - 2), view.centerX(), view.centerY())
        } else {
            val scale = max(w / pw, h / ph)
            matrix.setScale(pw * scale / w, ph * scale / h, w / 2, h / 2)
        }
        texture.setTransform(matrix)
    }

    private fun capture(part: List<Double>, result: MethodChannel.Result) {
        val camera = device
        val open = session
        if (camera == null || open == null || taking != null) {
            result.error("capture_failed", "The camera is not ready.", null)
            return
        }
        taking = result to part
        try {
            val still = camera.createCaptureRequest(CameraDevice.TEMPLATE_STILL_CAPTURE)
            still.addTarget(reader!!.surface)
            focus(still)
            open.capture(still.build(), object : CameraCaptureSession.CaptureCallback() {
                override fun onCaptureFailed(
                    session: CameraCaptureSession, request: CaptureRequest, failure: CaptureFailure,
                ) = taken(null)
            }, work)
        } catch (_: Exception) {
            taken(null)
        }
    }

    private fun taken(bytes: ByteArray?) {
        val (result, part) = taking ?: return
        taking = null
        val photo = bytes?.let { runCatching { cut(it, part) }.getOrNull() }
        main.post {
            if (photo == null) result.error("capture_failed", "No image was captured.", null)
            else result.success(photo)
        }
    }

    /** Turns the photo upright and keeps the part inside the frame. */
    private fun cut(bytes: ByteArray, part: List<Double>): ByteArray {
        @Suppress("DEPRECATION")
        val turn = activity.windowManager.defaultDisplay.rotation * 90
        val raw = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        val upright = Matrix().apply { postRotate(((sensor - turn + 360) % 360).toFloat()) }
        val whole = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, upright, true)
        val w = texture.width.toDouble()
        val h = texture.height.toDouble()
        val scale = max(w / whole.width, h / whole.height)
        val left = (part[0] * w + (whole.width * scale - w) / 2) / scale
        val top = (part[1] * h + (whole.height * scale - h) / 2) / scale
        val x = left.roundToInt().coerceIn(0, whole.width - 1)
        val y = top.roundToInt().coerceIn(0, whole.height - 1)
        val width = (part[2] * w / scale).roundToInt().coerceIn(1, whole.width - x)
        val height = (part[3] * h / scale).roundToInt().coerceIn(1, whole.height - y)
        val shrink = (2000.0 / max(width, height)).coerceAtMost(1.0).toFloat()
        val small = Matrix().apply { postScale(shrink, shrink) }
        val card = Bitmap.createBitmap(whole, x, y, width, height, small, true)
        return ByteArrayOutputStream().also { card.compress(Bitmap.CompressFormat.JPEG, 90, it) }.toByteArray()
    }

    override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) = open()
    override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) = fit()
    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) = Unit
    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean = true

    override fun dispose() {
        gone = true
        app.setMethodCallHandler(null)
        work.post {
            runCatching { session?.close() }
            device?.close()
            reader?.close()
            taken(null)
            thread.quitSafely()
        }
    }
}
