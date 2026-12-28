package com.careycarroll.fitness_trainer

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.careycarroll.fitness_trainer/auto_backup"
        private const val REQ_PICK_BACKUP_FOLDER = 4107
    }

    private var pendingPickResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickBackupFolder" -> {
                        if (pendingPickResult != null) {
                            result.error("BUSY", "Folder picker already open", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_PICK_BACKUP_FOLDER)
                    }

                    "writeBackupFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        val content = call.argument<String>("content")
                        if (treeUriStr.isNullOrBlank() || fileName.isNullOrBlank() || content == null) {
                            result.error("INVALID_ARGS", "Missing treeUri, fileName, or content", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
                                val existingUri = findChildDocument(treeUri, treeDocId, fileName)
                                val docUri = existingUri ?: DocumentsContract.createDocument(
                                    contentResolver,
                                    parentUri,
                                    "application/json",
                                    fileName
                                ) ?: throw IllegalStateException("Failed to create backup document")

                                contentResolver.openOutputStream(docUri, "wt")?.use { out ->
                                    out.write(content.toByteArray(Charsets.UTF_8))
                                    out.flush()
                                } ?: throw IllegalStateException("Failed to open output stream")

                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("WRITE_FAILED", e.message, null) }
                            }
                        }
                    }

                    "pruneOldBackups" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val prefix = call.argument<String>("prefix") ?: "fitness_trainer_backup_"
                        val keepCount = call.argument<Int>("keepCount") ?: 0
                        if (treeUriStr.isNullOrBlank() || keepCount <= 0) {
                            result.success(0)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
                                val matches = mutableListOf<Pair<String, String>>()
                                contentResolver.query(
                                    childrenUri,
                                    arrayOf(
                                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                                        DocumentsContract.Document.COLUMN_DISPLAY_NAME
                                    ),
                                    null,
                                    null,
                                    null
                                )?.use { cursor ->
                                    while (cursor.moveToNext()) {
                                        val docId = cursor.getString(0)
                                        val name = cursor.getString(1) ?: continue
                                        if (name.startsWith(prefix) && name.endsWith(".json")) {
                                            matches.add(name to docId)
                                        }
                                    }
                                }
                                val sorted = matches.sortedByDescending { it.first }
                                var deleted = 0
                                if (sorted.size > keepCount) {
                                    for ((_, docId) in sorted.subList(keepCount, sorted.size)) {
                                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                                        if (DocumentsContract.deleteDocument(contentResolver, docUri)) {
                                            deleted++
                                        }
                                    }
                                }
                                runOnUiThread { result.success(deleted) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PRUNE_FAILED", e.message, null) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun findChildDocument(treeUri: Uri, treeDocId: String, displayName: String): Uri? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
        contentResolver.query(
            childrenUri,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME
            ),
            null,
            null,
            null
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val docId = cursor.getString(0)
                val name = cursor.getString(1)
                if (name == displayName) {
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_BACKUP_FOLDER) {
            val callback = pendingPickResult
            pendingPickResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback?.success(null)
                return
            }
            val uri = data.data!!
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
                val docId = DocumentsContract.getTreeDocumentId(uri)
                val label = docId.substringAfterLast(':').substringAfterLast('/').ifBlank { "Selected Folder" }
                callback?.success(mapOf("uri" to uri.toString(), "label" to label))
            } catch (e: Exception) {
                callback?.error("PERMISSION_FAILED", e.message, null)
            }
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
