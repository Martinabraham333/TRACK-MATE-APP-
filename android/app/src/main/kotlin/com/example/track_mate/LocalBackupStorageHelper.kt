package com.example.track_mate

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class LocalBackupStorageHelper(private val activity: Activity) {
    companion object {
        const val CHANNEL_NAME = "com.example.track_mate/local_backup"
        const val REQUEST_CODE_PICK_FOLDER = 9104
    }

    private var pendingFolderResult: MethodChannel.Result? = null

    fun handleMethodCall(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickBackupFolder" -> launchFolderPicker(result)
            "writeBackup" -> {
                val treeUri = call.argument<String>("treeUri")
                val fileName = call.argument<String>("fileName") ?: "track_mate_latest.tmbk"
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null) {
                    result.success(mapOf("success" to false, "error" to "Missing backup bytes"))
                    return
                }
                Thread {
                    val response = if (!treeUri.isNullOrBlank()) {
                        writeToSafFolder(treeUri, fileName, bytes)
                    } else {
                        writeToDownloads(fileName, bytes)
                    }
                    activity.runOnUiThread { result.success(response) }
                }.start()
            }
            "getPlatformCapabilities" -> {
                result.success(
                    mapOf(
                        "sdkInt" to Build.VERSION.SDK_INT,
                        "supportsMediaStoreDownloads" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q),
                        "hasLegacyWritePermission" to hasLegacyWritePermission(activity)
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun launchFolderPicker(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("PICKER_ACTIVE", "Folder picker is already open.", null)
            return
        }
        pendingFolderResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
            )
        }
        activity.startActivityForResult(intent, REQUEST_CODE_PICK_FOLDER)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE_PICK_FOLDER) return false
        val callback = pendingFolderResult ?: return true
        pendingFolderResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            callback.success(null)
            return true
        }

        val treeUri = data.data!!
        return try {
            val takeFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            activity.contentResolver.takePersistableUriPermission(treeUri, takeFlags)
            callback.success(
                mapOf(
                    "uri" to treeUri.toString(),
                    "label" to friendlyLabelFromUri(treeUri)
                )
            )
            true
        } catch (e: Exception) {
            callback.error("PERMISSION_ERROR", e.message ?: "Failed to persist folder access.", null)
            true
        }
    }

    private fun friendlyLabelFromUri(uri: Uri): String {
        val seg = uri.lastPathSegment ?: return "Selected Folder"
        val cleaned = seg.substringAfter(':', seg)
        return if (cleaned.isBlank()) "Selected Folder" else cleaned
    }

    private fun hasLegacyWritePermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.WRITE_EXTERNAL_STORAGE
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun writeToSafFolder(
        treeUriString: String,
        fileName: String,
        bytes: ByteArray
    ): Map<String, Any> {
        val resolver = activity.contentResolver
        val treeUri = Uri.parse(treeUriString)

        val hasPersisted = resolver.persistedUriPermissions.any {
            it.uri == treeUri && it.isWritePermission
        }
        if (!hasPersisted) {
            return mapOf(
                "success" to false,
                "needsFolderSelection" to true,
                "error" to "Folder access was revoked. Please re-select your backup folder."
            )
        }

        val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
        val tempName = "$fileName.tmp"
        val prevName = "$fileName.prev"

        var tempUri: Uri? = null
        return try {
            // Remove any leftover staging temp file only
            findChildDocument(treeUri, parentDocId, tempName)?.let { staleTmp ->
                DocumentsContract.deleteDocument(resolver, staleTmp)
            }

            tempUri = DocumentsContract.createDocument(
                resolver,
                parentDocUri,
                "application/octet-stream",
                tempName
            ) ?: return mapOf("success" to false, "error" to "Could not create temporary backup file.")

            resolver.openOutputStream(tempUri, "w")?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: return mapOf("success" to false, "error" to "Could not open output stream.")

            val writtenSize = queryDocumentSize(tempUri)
            if (writtenSize != null && writtenSize != bytes.size.toLong()) {
                DocumentsContract.deleteDocument(resolver, tempUri)
                return mapOf("success" to false, "error" to "Incomplete backup write detected.")
            }

            val existingUri = findChildDocument(treeUri, parentDocId, fileName)
            var prevBackupUri: Uri? = null
            if (existingUri != null) {
                findChildDocument(treeUri, parentDocId, prevName)?.let { oldPrev ->
                    DocumentsContract.deleteDocument(resolver, oldPrev)
                }
                prevBackupUri = try {
                    DocumentsContract.renameDocument(resolver, existingUri, prevName)
                } catch (_: Exception) {
                    null
                }
                if (prevBackupUri == null) {
                    // Provider does not support rename; delete only our previous managed file after temp verified
                    DocumentsContract.deleteDocument(resolver, existingUri)
                }
            }

            val finalUri = try {
                DocumentsContract.renameDocument(resolver, tempUri, fileName)
            } catch (_: Exception) {
                null
            }

            if (finalUri == null) {
                // Fallback if provider doesn't support renameDocument
                val created = DocumentsContract.createDocument(
                    resolver,
                    parentDocUri,
                    "application/octet-stream",
                    fileName
                )
                if (created == null) {
                    // Roll back previous backup if we renamed it
                    if (prevBackupUri != null) {
                        try {
                            DocumentsContract.renameDocument(resolver, prevBackupUri, fileName)
                        } catch (_: Exception) {}
                    }
                    DocumentsContract.deleteDocument(resolver, tempUri)
                    return mapOf("success" to false, "error" to "Failed to finalize backup file.")
                }
                resolver.openOutputStream(created, "w")?.use { out ->
                    out.write(bytes)
                    out.flush()
                }
                DocumentsContract.deleteDocument(resolver, tempUri)
            }

            if (prevBackupUri != null) {
                try {
                    DocumentsContract.deleteDocument(resolver, prevBackupUri)
                } catch (_: Exception) {}
            }

            mapOf(
                "success" to true,
                "location" to "${friendlyLabelFromUri(treeUri)}/$fileName"
            )
        } catch (e: Exception) {
            if (tempUri != null) {
                try {
                    DocumentsContract.deleteDocument(resolver, tempUri)
                } catch (_: Exception) {}
            }
            mapOf("success" to false, "error" to (e.message ?: "SAF backup write failed"))
        }
    }

    private fun findChildDocument(treeUri: Uri, parentDocId: String, targetName: String): Uri? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )
        activity.contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameIdx)
                if (name == targetName) {
                    val docId = cursor.getString(idIdx)
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    private fun queryDocumentSize(uri: Uri): Long? {
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (idx >= 0 && !cursor.isNull(idx)) {
                        return cursor.getLong(idx)
                    }
                }
            }
        return null
    }

    private fun writeToDownloads(fileName: String, bytes: ByteArray): Map<String, Any> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = activity.contentResolver
            val relativePath = "${Environment.DIRECTORY_DOWNLOADS}/TrackMate/"
            val tempName = "$fileName.tmp"
            var tempUri: Uri? = null

            return try {
                // Clean up only stale temporary staging files owned by this app
                for (staleTmp in findOwnedDownloadUris(tempName, relativePath)) {
                    try {
                        resolver.delete(staleTmp, null, null)
                    } catch (_: SecurityException) {}
                }

                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, tempName)
                    put(MediaStore.Downloads.MIME_TYPE, "application/octet-stream")
                    put(MediaStore.Downloads.RELATIVE_PATH, relativePath)
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                tempUri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return mapOf("success" to false, "error" to "Could not create backup in Downloads.")

                resolver.openOutputStream(tempUri, "w")?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: run {
                    resolver.delete(tempUri, null, null)
                    return mapOf("success" to false, "error" to "Could not write backup stream.")
                }

                val writtenSize = queryDocumentSize(tempUri)
                if (writtenSize != null && writtenSize != bytes.size.toLong()) {
                    resolver.delete(tempUri, null, null)
                    return mapOf("success" to false, "error" to "Incomplete backup write; previous backup preserved.")
                }

                // Only delete previous backup(s) owned by this app install; never touch external user files.
                for (existingOwnedUri in findOwnedDownloadUris(fileName, relativePath)) {
                    try {
                        resolver.delete(existingOwnedUri, null, null)
                    } catch (_: SecurityException) {
                        // Owned by another install or user: keep it intact.
                    }
                }

                val finalizeValues = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.IS_PENDING, 0)
                }
                resolver.update(tempUri, finalizeValues, null, null)

                mapOf(
                    "success" to true,
                    "location" to "Downloads/TrackMate/$fileName"
                )
            } catch (e: Exception) {
                if (tempUri != null) {
                    try {
                        resolver.delete(tempUri, null, null)
                    } catch (_: Exception) {}
                }
                mapOf("success" to false, "error" to (e.message ?: "Downloads backup failed"))
            }
        }

        if (!hasLegacyWritePermission(activity)) {
            return mapOf(
                "success" to false,
                "needsFolderSelection" to true,
                "error" to "Please select a backup folder for automatic local backups on this Android version."
            )
        }

        return try {
            @Suppress("DEPRECATION")
            val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            val targetDir = File(downloadsDir, "TrackMate")
            if (!targetDir.exists()) targetDir.mkdirs()

            val targetFile = File(targetDir, fileName)
            val tempFile = File(targetDir, "$fileName.tmp")
            FileOutputStream(tempFile).use { out ->
                out.write(bytes)
                out.fd.sync()
            }
            if (tempFile.length() != bytes.size.toLong()) {
                tempFile.delete()
                return mapOf("success" to false, "error" to "Incomplete backup write.")
            }
            if (targetFile.exists()) {
                val prevFile = File(targetDir, "$fileName.prev")
                if (prevFile.exists()) prevFile.delete()
                targetFile.renameTo(prevFile)
                if (tempFile.renameTo(targetFile)) {
                    prevFile.delete()
                } else {
                    prevFile.renameTo(targetFile)
                    tempFile.delete()
                    return mapOf("success" to false, "error" to "Could not replace backup file.")
                }
            } else if (!tempFile.renameTo(targetFile)) {
                tempFile.delete()
                return mapOf("success" to false, "error" to "Could not finalize backup file.")
            }

            mapOf(
                "success" to true,
                "location" to "Downloads/TrackMate/$fileName"
            )
        } catch (e: Exception) {
            mapOf("success" to false, "error" to (e.message ?: "Downloads backup failed"))
        }
    }

    private fun findOwnedDownloadUris(fileName: String, relativePath: String): List<Uri> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return emptyList()
        val uris = mutableListOf<Uri>()
        val projection = arrayOf(MediaStore.Downloads._ID)
        val selection = "${MediaStore.Downloads.DISPLAY_NAME} = ? AND ${MediaStore.Downloads.RELATIVE_PATH} = ?"
        val args = arrayOf(fileName, relativePath)
        activity.contentResolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            args,
            null
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Downloads._ID)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                uris.add(ContentUris.withAppendedId(MediaStore.Downloads.EXTERNAL_CONTENT_URI, id))
            }
        }
        return uris
    }
}
