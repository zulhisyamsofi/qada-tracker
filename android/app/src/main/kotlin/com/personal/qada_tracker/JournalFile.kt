package com.personal.qada_tracker

import android.content.Context
import android.database.DatabaseErrorHandler
import android.database.DatabaseUtils
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDoneException
import android.util.Log
import java.io.File

/**
 * The only place that opens journal.sqlite. The app, widget, and alarms must
 * share Android's SQLite: a second copy of the library in this process would
 * drop the first copy's file locks (https://sqlite.org/howtocorrupt.html).
 */
internal object JournalFile {
    // Android's default handler deletes a damaged database. Records are never
    // deleted here; the caller gets the error and the file stays recoverable.
    private val keepDamagedFile = DatabaseErrorHandler { Log.e("JournalFile", "The journal database is damaged") }

    private fun file(context: Context) = File(context.filesDir, "journal.sqlite")

    /** For the app, which owns creating the file and its schema. */
    fun create(context: Context): SQLiteDatabase =
        SQLiteDatabase.openDatabase(file(context).path, null, SQLiteDatabase.CREATE_IF_NECESSARY, keepDamagedFile)

    /** For the widget and alarms. Null until the app has created the journal. */
    fun openExisting(context: Context, writable: Boolean = false): SQLiteDatabase? {
        val file = file(context)
        if (!file.exists()) return null
        return SQLiteDatabase.openDatabase(file.path, null,
            if (writable) SQLiteDatabase.OPEN_READWRITE else SQLiteDatabase.OPEN_READONLY, keepDamagedFile)
    }

    /** Reads without a cursor, whose window cannot hold a very large journal. */
    fun document(db: SQLiteDatabase, table: String): String? =
        try { DatabaseUtils.stringForQuery(db, "SELECT document FROM $table WHERE id = 1", null) }
        catch (_: SQLiteDoneException) { null }
}
