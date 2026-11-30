package com.example.sjmobile

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val SERTIFIKAT_CHANNEL = "com.example.sjmobile/sertifikat_pdf"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SERTIFIKAT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "savePdf" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val filename = call.argument<String>("filename") ?: "sertifikat.pdf"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_ARGS", "Data PDF kosong.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        result.success(savePdfToDevice(bytes, filename))
                    } catch (e: Exception) {
                        result.error("SAVE_FAILED", e.message ?: "Gagal menyimpan PDF.", null)
                    }
                }

                "openPdf" -> {
                    val uriStr = call.argument<String>("uri")
                    if (uriStr.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(openPdfUri(Uri.parse(uriStr)))
                }

                "sharePdf" -> {
                    val uriStr = call.argument<String>("uri")
                    val filename = call.argument<String>("filename") ?: "sertifikat.pdf"
                    if (uriStr.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(sharePdfUri(Uri.parse(uriStr), filename))
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun savePdfToDevice(bytes: ByteArray, rawName: String): Map<String, String> {
        val safeName = rawName.replace(Regex("[^A-Za-z0-9._-]"), "-")

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Gagal membuat file di folder Downloads.")

            try {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IllegalStateException("Gagal membuka stream file Downloads.")

                val done = ContentValues().apply {
                    put(MediaStore.Downloads.IS_PENDING, 0)
                }
                resolver.update(uri, done, null, null)
                return mapOf(
                    "uri" to uri.toString(),
                    "location" to "Downloads/$safeName",
                )
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        }

        val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
        if (!dir.exists()) dir.mkdirs()
        val outFile = File(dir, safeName)
        outFile.writeBytes(bytes)
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.sertifikat_fileprovider",
            outFile,
        )
        return mapOf(
            "uri" to uri.toString(),
            "location" to outFile.absolutePath,
        )
    }

    private fun openPdfUri(uri: Uri): Boolean {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/pdf")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun sharePdfUri(uri: Uri, filename: String): Boolean {
        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, filename)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            startActivity(Intent.createChooser(sendIntent, "Bagikan Sertifikat"))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}
