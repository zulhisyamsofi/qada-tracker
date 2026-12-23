package com.personal.qada_tracker

import android.content.Context
import android.database.sqlite.SQLiteException
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.SQLiteMode
import java.io.File

/** Runs the statements that lib/database.dart sends through JournalChannel. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [24, 35])
@SQLiteMode(SQLiteMode.Mode.NATIVE)
class JournalFileTest {
    private lateinit var context: Context
    private lateinit var file: File
    private lateinit var sql: JournalSql

    @Before fun setup() {
        context = RuntimeEnvironment.getApplication()
        file = File(context.filesDir, "journal.sqlite")
        file.delete()
        sql = JournalSql(context)
    }
    @After fun cleanup() { sql.closeAll(); file.delete() }

    private fun createJournal(document: String): Int {
        val db = sql.open()
        sql.execute(db, "CREATE TABLE journal (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)", emptyList())
        sql.execute(db, "PRAGMA user_version = 3", emptyList())
        sql.execute(db, "INSERT OR IGNORE INTO journal(id, document) VALUES(1, ?)", listOf(document))
        return db
    }
    private fun document(db: Int) = ((sql.select(db, "SELECT document FROM journal WHERE id = 1", emptyList())["rows"] as List<*>).single() as List<*>).single()

    @Test fun schemaVersionAndCompareAndSwapWorkOnAndroidSqlite() {
        val db = createJournal("one")
        assertEquals(listOf(listOf(3L)), sql.select(db, "PRAGMA user_version", emptyList())["rows"])
        assertEquals(1, (sql.select(db, "PRAGMA busy_timeout = 3000", emptyList())["rows"] as List<*>).size)
        sql.execute(db, "CREATE TABLE prayer_calendar (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)", emptyList())
        val swap = "UPDATE journal SET document = ? WHERE id = 1 AND document = ? AND (SELECT document FROM prayer_calendar WHERE id = 1) IS ?"
        assertEquals(0, sql.update(db, swap, listOf("two", "stale", null)))
        assertEquals(1, sql.update(db, swap, listOf("two", "one", null)))
        assertEquals("two", document(db))
    }

    @Test fun transactionsCommitAndRollBack() {
        val db = createJournal("one")
        sql.execute(db, "BEGIN TRANSACTION", emptyList())
        sql.execute(db, "INSERT OR REPLACE INTO journal(id, document) VALUES (1, ?)", listOf("two"))
        sql.execute(db, "ROLLBACK TRANSACTION", emptyList())
        assertEquals("one", document(db))
        sql.execute(db, "BEGIN TRANSACTION", emptyList())
        sql.execute(db, "INSERT OR REPLACE INTO journal(id, document) VALUES (1, ?)", listOf("three"))
        sql.execute(db, "COMMIT TRANSACTION", emptyList())
        assertEquals("three", document(db))
    }

    @Test fun widgetReadsCannotReleaseTheAppsWriteLock() {
        val db = createJournal("{}")
        JournalFile.openExisting(context, writable = true)!!.use { other ->
            other.rawQuery("PRAGMA busy_timeout = 1", null).use { it.moveToFirst() }
            sql.execute(db, "BEGIN TRANSACTION", emptyList())
            // Opening and closing one more connection must keep the lock.
            try { PrayerWidgetStore.read(context) } catch (_: SQLiteException) { }
            try { other.execSQL("UPDATE journal SET document = 'lost'"); fail("Wrote during the app's transaction") }
            catch (_: SQLiteException) { }
            sql.execute(db, "COMMIT TRANSACTION", emptyList())
        }
        assertEquals("{}", document(db))
    }

    @Test fun closingAnOldConnectionKeepsItsReplacementOpen() {
        val old = createJournal("one")
        val replacement = sql.open()
        sql.close(old)
        sql.close(old)
        assertEquals("one", document(replacement))
    }

    @Test @Config(sdk = [35]) fun aJournalLargerThanTheDefaultCursorWindowIsReadable() {
        val large = "{\"note\":\"" + "x".repeat(5_000_000) + "\"}"
        val db = createJournal(large)
        assertEquals(large, document(db))
        assertEquals(5_000_000, PrayerWidgetStore.read(context)!!.getString("note").length)
    }

    @Test fun aDamagedDatabaseIsReportedAndNeverDeleted() {
        val damaged = ByteArray(8192) { 7 }
        file.writeBytes(damaged)
        try { PrayerWidgetStore.read(context); fail("Read a damaged database") } catch (_: SQLiteException) { }
        try { document(sql.open()); fail("Opened a damaged database") } catch (_: SQLiteException) { }
        assertArrayEquals(damaged, file.readBytes())
    }
}
