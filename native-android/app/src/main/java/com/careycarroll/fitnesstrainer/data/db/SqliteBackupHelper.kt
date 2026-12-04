package com.careycarroll.fitnesstrainer.data.db

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.provider.DocumentsContract
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

data class DbImportSummary(
    val customExercises: Int,
    val sessions: Int,
    val sets: Int,
    val templates: Int
)

object SqliteBackupHelper {
    private val TABLES = listOf(
        "exercises",
        "workout_sessions",
        "workout_blocks",
        "logged_sets",
        "performance_records",
        "plans",
        "workout_templates",
        "equipment_profiles",
        "body_metrics",
        "user_settings",
        "meal_logs",
        "meal_presets"
    )

    suspend fun exportDbToUri(context: Context, uri: Uri, db: AppDatabase) = withContext(Dispatchers.IO) {
        db.openHelper.writableDatabase.query("PRAGMA wal_checkpoint(FULL)").close()
        val dbFile = context.getDatabasePath("fitness_trainer.db")
        context.contentResolver.openOutputStream(uri, "wt")?.use { out ->
            dbFile.inputStream().use { it.copyTo(out) }
        } ?: context.contentResolver.openOutputStream(uri)?.use { out ->
            dbFile.inputStream().use { it.copyTo(out) }
        }
    }

    suspend fun exportDbToTreeUri(
        context: Context,
        treeUri: Uri,
        db: AppDatabase,
        fileName: String = "fitness-trainer-backup-${java.time.LocalDate.now()}.db"
    ) = withContext(Dispatchers.IO) {
        val resolver = context.contentResolver
        val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
        var targetDocUri: Uri? = null
        resolver.query(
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
                if (name == fileName) {
                    targetDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    break
                }
            }
        }
        val docUri = targetDocUri ?: run {
            val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
            DocumentsContract.createDocument(resolver, parentDocUri, "application/octet-stream", fileName)
                ?: error("Unable to create backup file in selected folder")
        }
        exportDbToUri(context, docUri, db)
    }

    suspend fun importDbFromUri(context: Context, uri: Uri, db: AppDatabase): DbImportSummary = withContext(Dispatchers.IO) {
        val tmp = File.createTempFile("import_backup_", ".db", context.cacheDir)
        try {
            context.contentResolver.openInputStream(uri)?.use { input ->
                tmp.outputStream().use { input.copyTo(it) }
            } ?: error("Unable to open selected file")

            val src = SQLiteDatabase.openDatabase(tmp.absolutePath, null, SQLiteDatabase.OPEN_READONLY)
            val dst = db.openHelper.writableDatabase
            val counts = mutableMapOf<String, Int>()
            src.use { s ->
                dst.beginTransaction()
                try {
                    for (table in TABLES) {
                        if (!tableExists(s, table)) continue
                        val dstCols = getTableColumns(dst, table)
                        val srcCols = getTableColumns(s, table)
                        val common = dstCols.filter { it in srcCols }
                        if (common.isEmpty()) continue

                        val placeholders = common.joinToString(",") { "?" }
                        val sql = "INSERT OR REPLACE INTO $table (${common.joinToString(",")}) VALUES ($placeholders)"
                        val where = if (table == "exercises") "WHERE is_custom = 1" else ""
                        var rowsCopied = 0
                        s.rawQuery("SELECT ${common.joinToString(",")} FROM $table $where", null).use { c ->
                            while (c.moveToNext()) {
                                val args = Array<Any?>(common.size) { idx ->
                                    when (c.getType(idx)) {
                                        android.database.Cursor.FIELD_TYPE_NULL -> null
                                        android.database.Cursor.FIELD_TYPE_INTEGER -> c.getLong(idx)
                                        android.database.Cursor.FIELD_TYPE_FLOAT -> c.getDouble(idx)
                                        android.database.Cursor.FIELD_TYPE_BLOB -> c.getBlob(idx)
                                        else -> c.getString(idx)
                                    }
                                }
                                dst.execSQL(sql, args)
                                rowsCopied += 1
                            }
                        }
                        counts[table] = rowsCopied
                    }
                    dst.setTransactionSuccessful()
                } finally {
                    dst.endTransaction()
                }
            }
            DbImportSummary(
                customExercises = counts["exercises"] ?: 0,
                sessions = counts["workout_sessions"] ?: 0,
                sets = counts["logged_sets"] ?: 0,
                templates = counts["workout_templates"] ?: 0
            )
        } finally {
            tmp.delete()
        }
    }

    private fun tableExists(db: SQLiteDatabase, table: String): Boolean =
        db.rawQuery("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", arrayOf(table)).use { it.moveToFirst() }

    private fun getTableColumns(db: SQLiteDatabase, table: String): Set<String> {
        val cols = mutableSetOf<String>()
        db.rawQuery("PRAGMA table_info($table)", null).use { c ->
            val nameIdx = c.getColumnIndex("name")
            while (c.moveToNext()) {
                if (nameIdx >= 0) cols.add(c.getString(nameIdx))
            }
        }
        return cols
    }

    private fun getTableColumns(db: androidx.sqlite.db.SupportSQLiteDatabase, table: String): Set<String> {
        val cols = mutableSetOf<String>()
        db.query("PRAGMA table_info($table)").use { c ->
            val nameIdx = c.getColumnIndex("name")
            while (c.moveToNext()) {
                if (nameIdx >= 0) cols.add(c.getString(nameIdx))
            }
        }
        return cols
    }
}
