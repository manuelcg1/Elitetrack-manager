package site.elitetrack.app

import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

private const val XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"

class MainActivity : FlutterFragmentActivity() {

    private var pending: Pair<File, MethodChannel.Result>? = null

    // Android 9 o anterior: el usuario elige dónde guardar, sin pedir permiso de almacenamiento.
    private val chooseFile = registerForActivityResult(ActivityResultContracts.CreateDocument(XLSX)) { uri ->
        val (file, result) = pending ?: return@registerForActivityResult
        pending = null
        if (uri == null) {
            result.success(null)
        } else {
            save(result) {
                copy(file, uri)
                "elegida"
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "site.elitetrack.app/descargas")
            .setMethodCallHandler { call, result ->
                if (call.method != "guardar") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val file = File(call.argument<String>("ruta")!!)
                val name = call.argument<String>("nombre")!!
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    save(result) {
                        saveToDownloads(file, name)
                        "descargas"
                    }
                } else {
                    pending?.second?.success(null)
                    pending = file to result
                    try {
                        chooseFile.launch(name)
                    } catch (e: Exception) {
                        pending = null
                        result.error("guardar", e.message, null)
                    }
                }
            }
    }

    private fun save(result: MethodChannel.Result, work: () -> String) {
        thread {
            val outcome = runCatching(work)
            runOnUiThread {
                outcome.fold({ result.success(it) }, { result.error("guardar", it.message, null) })
            }
        }
    }

    private fun copy(file: File, uri: Uri) {
        val output = contentResolver.openOutputStream(uri) ?: throw IOException("Sin acceso al archivo")
        output.use { out -> file.inputStream().use { it.copyTo(out) } }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun saveToDownloads(file: File, name: String) {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, XLSX)
            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IOException("No se pudo crear el archivo")
        try {
            copy(file, uri)
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }
}
