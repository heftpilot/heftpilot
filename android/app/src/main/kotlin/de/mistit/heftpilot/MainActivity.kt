package de.mistit.heftpilot

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// Files for the parents' account in the web view: the Android web view has
// no file picker of its own (iOS has). "foto" lets the camera app take one
// photo into the cache, "waehlen" opens the system's picker; both answer
// with content addresses the page uploads.
class MainActivity : FlutterActivity() {
    private var offen: MethodChannel.Result? = null
    private var foto: Uri? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "heftpilot/dateien")
            .setMethodCallHandler { call, result ->
                if (offen != null) {
                    result.error("offen", "Es ist schon eine Auswahl offen.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "foto" -> {
                        offen = result
                        if (kameraErlaubt()) fotoAufnehmen()
                        else requestPermissions(arrayOf(Manifest.permission.CAMERA), KAMERA)
                    }
                    "waehlen" -> {
                        offen = result
                        val typen = call.argument<List<String>>("typen") ?: listOf("*/*")
                        val mehrere = call.argument<Boolean>("mehrere") ?: false
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType(if (typen.size == 1) typen[0] else "*/*")
                            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, mehrere)
                        if (typen.size > 1) intent.putExtra(Intent.EXTRA_MIME_TYPES, typen.toTypedArray())
                        starten(intent, WAEHLEN)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // The CAMERA permission is in the manifest (QR scanner), so the camera
    // app may only be asked once it is granted.
    private fun kameraErlaubt() =
        checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

    private fun fotoAufnehmen() {
        val ordner = File(cacheDir, "fotos").apply { mkdirs() }
        ordner.listFiles()?.forEach { it.delete() } // only the newest is needed
        val datei = File(ordner, "heftseite-${System.currentTimeMillis()}.jpg")
        val uri = FileProvider.getUriForFile(this, "$packageName.dateien", datei)
        foto = uri
        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
            .putExtra(MediaStore.EXTRA_OUTPUT, uri)
            .addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        starten(intent, FOTO)
    }

    private fun starten(intent: Intent, code: Int) {
        try {
            startActivityForResult(intent, code)
        } catch (e: ActivityNotFoundException) {
            antworten { it.error("keine_app", "Keine App dafür auf dem Gerät.", null) }
        }
    }

    private fun antworten(was: (MethodChannel.Result) -> Unit) {
        val r = offen ?: return
        offen = null
        was(r)
    }

    override fun onRequestPermissionsResult(code: Int, rechte: Array<out String>, ergebnis: IntArray) {
        super.onRequestPermissionsResult(code, rechte, ergebnis)
        if (code != KAMERA) return
        if (ergebnis.firstOrNull() == PackageManager.PERMISSION_GRANTED) fotoAufnehmen()
        else antworten { it.error("kamera", "Keine Kamera-Erlaubnis.", null) }
    }

    @Deprecated("startActivityForResult is enough for one picker at a time")
    override fun onActivityResult(code: Int, ergebnis: Int, daten: Intent?) {
        super.onActivityResult(code, ergebnis, daten)
        when (code) {
            FOTO -> {
                val uri = foto
                foto = null
                antworten { it.success(if (ergebnis == Activity.RESULT_OK) uri?.toString() else null) }
            }
            WAEHLEN -> {
                val uris = mutableListOf<String>()
                if (ergebnis == Activity.RESULT_OK && daten != null) {
                    val clip = daten.clipData
                    if (clip != null) {
                        for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri.toString())
                    } else {
                        daten.data?.let { uris.add(it.toString()) }
                    }
                }
                antworten { it.success(uris) }
            }
        }
    }

    companion object {
        private const val FOTO = 4711
        private const val WAEHLEN = 4712
        private const val KAMERA = 4713
    }
}
