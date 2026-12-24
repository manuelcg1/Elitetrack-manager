package site.elitetrack.app

import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.concurrent.thread

private const val XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"

class MainActivity : FlutterFragmentActivity() {

    private var pending: Pair<File, MethodChannel.Result>? = null

    // Android 9 o anterior: el usuario elige dónde guardar, sin pedir permiso de almacenamiento.
    private val chosen = { uri: Uri? ->
        pending?.let { (file, result) ->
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
        Unit
    }
    private val chooseExcel = registerForActivityResult(ActivityResultContracts.CreateDocument(XLSX), chosen)
    private val chooseAny = registerForActivityResult(ActivityResultContracts.CreateDocument("*/*"), chosen)

    // PDF: un solo hilo, porque PdfRenderer abre una página a la vez.
    private val pdfWorker = Executors.newSingleThreadExecutor()
    private var pdf: Triple<String, ParcelFileDescriptor, PdfRenderer>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "site.elitetrack.app/descargas")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pdfPaginas" -> return@setMethodCallHandler pdfWork(result) {
                        renderer(call.argument<String>("ruta")!!).pageCount
                    }
                    "pdfPagina" -> return@setMethodCallHandler pdfWork(result) {
                        renderPage(
                            call.argument<String>("ruta")!!,
                            call.argument<Int>("indice")!!,
                            call.argument<Int>("ancho")!!,
                        )
                    }
                    "pdfCerrar" -> return@setMethodCallHandler pdfWork(result) {
                        closePdf()
                        null
                    }
                    "guardar" -> {}
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                val file = File(call.argument<String>("ruta")!!)
                val name = call.argument<String>("nombre")!!
                val type = call.argument<String>("tipo") ?: XLSX
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    save(result) {
                        saveToDownloads(file, name, type)
                        "descargas"
                    }
                } else {
                    pending?.second?.success(null)
                    pending = file to result
                    try {
                        (if (type == XLSX) chooseExcel else chooseAny).launch(name)
                    } catch (e: Exception) {
                        pending = null
                        result.error("guardar", e.message, null)
                    }
                }
            }
    }

    override fun onDestroy() {
        pdfWorker.execute { closePdf() }
        pdfWorker.shutdown()
        super.onDestroy()
    }

    private fun pdfWork(result: MethodChannel.Result, work: () -> Any?) {
        pdfWorker.execute {
            val outcome = runCatching(work)
            runOnUiThread {
                outcome.fold({ result.success(it) }, { result.error("pdf", it.message, null) })
            }
        }
    }

    private fun renderer(path: String): PdfRenderer {
        pdf?.let { if (it.first == path) return it.third }
        closePdf()
        val fd = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
        val r = try {
            PdfRenderer(fd)
        } catch (e: Exception) {
            fd.close()
            throw e
        }
        pdf = Triple(path, fd, r)
        return r
    }

    private fun closePdf() {
        pdf?.let {
            runCatching { it.third.close() }
            runCatching { it.second.close() }
        }
        pdf = null
    }

    /** Una página como JPEG del ancho pedido (en píxeles), con fondo blanco. */
    private fun renderPage(path: String, index: Int, width: Int): ByteArray {
        renderer(path).openPage(index).use { page ->
            val w = width.coerceIn(200, 2000)
            val h = (w.toLong() * page.height / page.width).toInt().coerceIn(1, 4000)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            try {
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                val out = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.JPEG, 90, out)
                return out.toByteArray()
            } finally {
                bitmap.recycle()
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
    private fun saveToDownloads(file: File, name: String, type: String) {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, type)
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
