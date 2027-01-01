package dev.kasvo.kasvo

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File
import java.io.InputStream
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

private const val SAVE = 41
private const val OPEN = 42
private const val NOTIFY = 43
private const val CAMERA = 44
private const val GALLERY = 45
private const val PHOTO_SIDE = 1600
// A profile picture is shown small.
private const val SQUARE_SIDE = 384
// The page is in site/privacy.html.
private const val PRIVACY_POLICY = "https://kasvo.saranmahadev.in/privacy.html"
const val EXTRA_OPEN = "open"
// Backups carry receipt photos.
private const val MAX_BYTES = 100 * 1024 * 1024

class MainActivity : FlutterActivity() {
    // Loaded once, so the first cue is not late.
    private val cues by lazy { Cues(this) }

    // The one file request waiting for the picker to return.
    private var pending: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null
    private var pendingNotify: MethodChannel.Result? = null
    private var launchAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) launchAction = intent?.getStringExtra(EXTRA_OPEN)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(EXTRA_OPEN)?.let { launchAction = it }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode != NOTIFY) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }
        pendingNotify?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
        )
        pendingNotify = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        cues
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kasvo/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareText" -> {
                        val send = Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                        startActivity(Intent.createChooser(send, null))
                        result.success(null)
                    }
                    "setSecure" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    // The browser opens it; Kasvo has no network permission.
                    "openPrivacyPolicy" -> try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(PRIVACY_POLICY)))
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    }
                    "biometricsAvailable" -> result.success(biometricsAvailable())
                    "authenticate" ->
                        authenticate(call.argument<String>("reason") ?: "Unlock", result)
                    "saveFile" -> pick(
                        result,
                        Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")),
                        SAVE,
                        call.argument<ByteArray>("bytes"),
                    )
                    "openFile" ->
                        pick(result, Intent(Intent.ACTION_OPEN_DOCUMENT), OPEN, null)
                    "takeLaunchAction" -> {
                        result.success(launchAction)
                        launchAction = null
                    }
                    "requestNotifications" -> when {
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                            PackageManager.PERMISSION_GRANTED -> result.success(true)
                        pendingNotify != null -> result.success(false)
                        else -> {
                            pendingNotify = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                NOTIFY,
                            )
                        }
                    }
                    "pickPhoto" -> pickPhoto(
                        result,
                        call.argument<Boolean>("camera") == true,
                        call.argument<Boolean>("square") == true,
                    )
                    "renderPdf" -> try {
                        result.success(renderPdf(call.argument("blocks")!!))
                    } catch (e: Exception) {
                        result.error("pdf", "The report could not be made", null)
                    }
                    "updateWidgets" -> {
                        @Suppress("UNCHECKED_CAST")
                        saveWidgets(this, call.arguments as Map<String, String>)
                        result.success(null)
                    }
                    "feel" -> {
                        cues.feel(
                            call.argument("cue")!!,
                            call.argument<Boolean>("sound") == true,
                            call.argument<Boolean>("haptic") == true,
                        )
                        result.success(null)
                    }
                    "notify" -> {
                        sendBroadcast(
                            Intent(this, ReminderReceiver::class.java)
                                .putExtra("id", call.argument<Int>("id") ?: 0)
                                .putExtra("title", call.argument<String>("title"))
                                .putExtra("body", call.argument<String>("body")),
                        )
                        result.success(null)
                    }
                    "scheduleReminders" -> {
                        Reminders.replace(
                            this,
                            call.argument<List<Map<String, Any>>>("reminders") ?: emptyList(),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun photoFile() = File(cacheDir, "receipt.jpg")

    private var cutSquare = false

    private fun pickPhoto(result: MethodChannel.Result, camera: Boolean, square: Boolean) {
        if (pending != null) {
            result.error("busy", "A file is already being chosen", null)
            return
        }
        pending = result
        cutSquare = square
        try {
            if (camera) {
                val uri = FileProvider.getUriForFile(this, "$packageName.photos", photoFile())
                val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
                    .putExtra(MediaStore.EXTRA_OUTPUT, uri)
                    .addFlags(
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                            Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                intent.clipData = ClipData.newRawUri(null, uri)
                startActivityForResult(intent, CAMERA)
            } else {
                startActivityForResult(
                    Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("image/*"),
                    GALLERY,
                )
            }
        } catch (e: ActivityNotFoundException) {
            pending = null
            result.success(null)
        }
    }

    /** The image turned upright and made small, as a JPEG. */
    private fun shrink(open: () -> InputStream): ByteArray {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open().use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= PHOTO_SIDE) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val image = open().use { BitmapFactory.decodeStream(it, null, options) }!!
        val turn = open().use {
            when (ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        }
        val side = minOf(image.width, image.height)
        val width = if (cutSquare) side else image.width
        val height = if (cutSquare) side else image.height
        val limit = if (cutSquare) SQUARE_SIDE else PHOTO_SIDE
        val scale = minOf(1f, limit.toFloat() / maxOf(width, height))
        val matrix = Matrix().apply {
            postScale(scale, scale)
            postRotate(turn)
        }
        val small = Bitmap.createBitmap(
            image,
            (image.width - width) / 2,
            (image.height - height) / 2,
            width,
            height,
            matrix,
            true,
        )
        val out = ByteArrayOutputStream()
        small.compress(Bitmap.CompressFormat.JPEG, 80, out)
        return out.toByteArray()
    }

    private fun photoTaken(requestCode: Int, resultCode: Int, data: Intent?) {
        val result = pending ?: return
        pending = null
        val uri = data?.data
        try {
            if (resultCode != RESULT_OK || (requestCode == GALLERY && uri == null)) {
                result.success(null)
            } else if (requestCode == CAMERA) {
                result.success(shrink { photoFile().inputStream() })
            } else {
                result.success(shrink { contentResolver.openInputStream(uri!!)!! })
            }
        } catch (e: Exception) {
            result.error("photo", "The photo could not be read", null)
        } finally {
            // Nothing is left unencrypted behind.
            photoFile().delete()
        }
    }

    private fun pick(
        result: MethodChannel.Result,
        intent: Intent,
        code: Int,
        bytes: ByteArray?,
    ) {
        if (pending != null) {
            result.error("busy", "A file is already being chosen", null)
            return
        }
        pending = result
        pendingBytes = bytes
        startActivityForResult(
            intent.addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"),
            code,
        )
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == CAMERA || requestCode == GALLERY) {
            photoTaken(requestCode, resultCode, data)
            return
        }
        if (requestCode != SAVE && requestCode != OPEN) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val bytes = pendingBytes
        pending = null
        pendingBytes = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE) false else null)
            return
        }
        try {
            if (requestCode == SAVE) {
                contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes!!) }
                result.success(true)
            } else {
                contentResolver.openInputStream(uri)!!.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        out.write(buffer, 0, n)
                        require(out.size() <= MAX_BYTES) { "too large" }
                    }
                    result.success(out.toByteArray())
                }
            }
        } catch (e: Exception) {
            result.error("file", "The file could not be read or written", null)
        }
    }

    private fun biometricsAvailable(): Boolean = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
            getSystemService(BiometricManager::class.java)
                .canAuthenticate() == BiometricManager.BIOMETRIC_SUCCESS
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ->
            packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        else -> false
    }

    private fun authenticate(reason: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            result.success(false)
            return
        }
        var answered = false
        fun answer(ok: Boolean) {
            if (!answered) result.success(ok)
            answered = true
        }
        BiometricPrompt.Builder(this)
            .setTitle(reason)
            .setNegativeButton("Use PIN", mainExecutor) { _, _ -> answer(false) }
            .build()
            .authenticate(
                CancellationSignal(),
                mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(
                        r: BiometricPrompt.AuthenticationResult
                    ) = answer(true)

                    override fun onAuthenticationError(code: Int, message: CharSequence) =
                        answer(false)
                },
            )
    }
}
