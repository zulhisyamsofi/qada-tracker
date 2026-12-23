package com.personal.qada_tracker

import android.content.Context
import android.database.AbstractWindowedCursor
import android.database.Cursor
import android.database.CursorWindow
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteProgram
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Runs the Flutter app's SQL on Android's SQLite; see lib/storage/open_native.dart. */
internal class JournalChannel(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "qada_tracker/journal")
    private val sql = JournalSql(context)
    private val main = Handler(Looper.getMainLooper())
    // Android ties a transaction to its thread, so every statement uses this one.
    private val executor = Executors.newSingleThreadExecutor()

    init {
        channel.setMethodCallHandler { call, result ->
            executor.execute {
                try {
                    val value = run(call)
                    main.post { result.success(value) }
                } catch (error: Exception) {
                    Log.w("JournalChannel", "Journal ${call.method} failed", error)
                    main.post { result.error("journal", error.message, null) }
                }
            }
        }
    }

    private fun run(call: MethodCall): Any? {
        if (call.method == "open") return sql.open()
        val db = call.argument<Int>("db")!!
        if (call.method == "close") { sql.close(db); return null }
        val statement = call.argument<String>("sql")!!
        val args = call.argument<List<Any?>>("args")!!
        return when (call.method) {
            "select" -> sql.select(db, statement, args)
            "update" -> sql.update(db, statement, args)
            "insert" -> sql.insert(db, statement, args)
            "execute" -> { sql.execute(db, statement, args); null }
            else -> throw IllegalArgumentException("Unknown journal method ${call.method}")
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        executor.execute { sql.closeAll() }
        executor.shutdown()
    }
}

/** Numbered connections, so closing an old one cannot close its replacement. */
internal class JournalSql(private val context: Context) {
    private val open = mutableMapOf<Int, SQLiteDatabase>()
    private var lastId = 0

    fun open(): Int {
        val db = JournalFile.create(context)
        open[++lastId] = db
        return lastId
    }

    private fun db(id: Int) = checkNotNull(open[id]) { "The journal is closed." }

    fun select(id: Int, sql: String, args: List<Any?>): Map<String, Any> =
        db(id).rawQueryWithFactory({ _, driver, table, query ->
            bind(query, args)
            android.database.sqlite.SQLiteCursor(driver, table, query)
        }, sql, null, "").use { cursor ->
            // The default 2 MB window cannot return a very large journal.
            if (Build.VERSION.SDK_INT >= 28) (cursor as AbstractWindowedCursor).window = CursorWindow("journal", WINDOW_BYTES)
            val rows = mutableListOf<List<Any?>>()
            while (cursor.moveToNext()) rows.add((0 until cursor.columnCount).map { value(cursor, it) })
            mapOf("columns" to cursor.columnNames.toList(), "rows" to rows)
        }

    fun update(id: Int, sql: String, args: List<Any?>): Int =
        db(id).compileStatement(sql).use { bind(it, args); it.executeUpdateDelete() }

    fun insert(id: Int, sql: String, args: List<Any?>): Long =
        db(id).compileStatement(sql).use { bind(it, args); it.executeInsert() }

    fun execute(id: Int, sql: String, args: List<Any?>) =
        db(id).compileStatement(sql).use { bind(it, args); it.execute() }

    fun close(id: Int) {
        val db = open.remove(id) ?: return
        if (db.inTransaction()) db.execSQL("ROLLBACK")
        db.close()
    }

    fun closeAll() { for (id in open.keys.toList()) close(id) }

    private fun bind(statement: SQLiteProgram, args: List<Any?>) = args.forEachIndexed { index, value ->
        when (value) {
            null -> statement.bindNull(index + 1)
            is Int -> statement.bindLong(index + 1, value.toLong())
            is Long -> statement.bindLong(index + 1, value)
            is Double -> statement.bindDouble(index + 1, value)
            is ByteArray -> statement.bindBlob(index + 1, value)
            else -> statement.bindString(index + 1, value as String)
        }
    }

    private fun value(cursor: Cursor, column: Int): Any? = when (cursor.getType(column)) {
        Cursor.FIELD_TYPE_NULL -> null
        Cursor.FIELD_TYPE_INTEGER -> cursor.getLong(column)
        Cursor.FIELD_TYPE_FLOAT -> cursor.getDouble(column)
        Cursor.FIELD_TYPE_BLOB -> cursor.getBlob(column)
        else -> cursor.getString(column)
    }

    private companion object { const val WINDOW_BYTES = 32L * 1024 * 1024 }
}
