package com.example.mobile

import android.content.ContentValues
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
	private val CHANNEL = "offline_comm/media"

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			when (call.method) {
				"saveFileToGallery" -> {
					val filePath = call.argument<String>("filePath")
					val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
					if (filePath == null) {
						result.error("no_path", "filePath is null", null)
						return@setMethodCallHandler
					}
					val ok = saveFileToGallery(filePath, mimeType)
					if (ok) result.success(true) else result.error("save_failed", "Could not save file", null)
				}
				else -> result.notImplemented()
			}
		}
	}

	private fun saveFileToGallery(filePath: String, mimeType: String): Boolean {
		try {
			val file = File(filePath)
			val resolver = applicationContext.contentResolver
			val displayName = file.name

			val values = ContentValues().apply {
				put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
				put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
					val relPath = if (mimeType.startsWith("image")) "Pictures/OfflineCommunication" else "Movies/OfflineCommunication"
					put(MediaStore.MediaColumns.RELATIVE_PATH, relPath)
					put(MediaStore.MediaColumns.IS_PENDING, 1)
				}
			}

			val collection = if (mimeType.startsWith("image")) {
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
				else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
			} else {
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
				else MediaStore.Video.Media.EXTERNAL_CONTENT_URI
			}

			val uri = resolver.insert(collection, values) ?: return false

			resolver.openOutputStream(uri).use { out ->
				FileInputStream(file).use { input ->
					input.copyTo(out!!)
				}
			}

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
				values.clear()
				values.put(MediaStore.MediaColumns.IS_PENDING, 0)
				resolver.update(uri, values, null, null)
			}

			return true
		} catch (e: Exception) {
			e.printStackTrace()
			return false
		}
	}
}
