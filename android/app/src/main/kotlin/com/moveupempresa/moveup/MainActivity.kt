package com.moveupempresa.moveup

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.provider.CalendarContract
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

// add_2_calendar's "open the calendar app's add-event screen and let the
// user save it" only resolves its Future as soon as the screen opens, not
// when the user actually saves - so looping it per session just replaces
// the same on-screen draft instead of adding every session. Inserting
// directly into the calendar provider here adds all of them in one shot,
// silently, using the READ/WRITE_CALENDAR permission requested below.
class MainActivity : FlutterActivity() {
    private val channelName = "atryum/calendar"
    private val calendarPermissionRequestCode = 4201
    private var pendingResult: MethodChannel.Result? = null
    private var pendingEvents: List<Map<String, Any?>>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            if (call.method == "addEvents") {
                @Suppress("UNCHECKED_CAST")
                val events = call.argument<List<Map<String, Any?>>>("events") ?: emptyList()
                if (hasCalendarPermission()) {
                    result.success(insertEvents(events))
                } else {
                    pendingResult = result
                    pendingEvents = events
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR),
                        calendarPermissionRequestCode
                    )
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun hasCalendarPermission(): Boolean {
        return ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (requestCode == calendarPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            val events = pendingEvents ?: emptyList()
            pendingEvents = null
            val result = pendingResult
            pendingResult = null
            if (granted) {
                result?.success(insertEvents(events))
            } else {
                result?.error("PERMISSION_DENIED", "Calendar permission denied", null)
            }
        } else {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    private fun defaultCalendarId(): Long? {
        val projection = arrayOf(CalendarContract.Calendars._ID)
        val selection = "${CalendarContract.Calendars.VISIBLE} = 1 AND " +
            "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ${CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR}"
        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            selection,
            null,
            "${CalendarContract.Calendars.IS_PRIMARY} DESC"
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                return cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Calendars._ID))
            }
        }
        return null
    }

    private fun insertEvents(events: List<Map<String, Any?>>): Int {
        val calendarId = defaultCalendarId() ?: return 0
        val timeZoneId = TimeZone.getDefault().id
        var added = 0
        for (event in events) {
            val values = ContentValues().apply {
                put(CalendarContract.Events.CALENDAR_ID, calendarId)
                put(CalendarContract.Events.TITLE, event["title"] as? String ?: "")
                put(CalendarContract.Events.DESCRIPTION, event["description"] as? String)
                put(CalendarContract.Events.EVENT_LOCATION, event["location"] as? String)
                put(CalendarContract.Events.DTSTART, (event["startMillis"] as Number).toLong())
                put(CalendarContract.Events.DTEND, (event["endMillis"] as Number).toLong())
                put(CalendarContract.Events.EVENT_TIMEZONE, timeZoneId)
                val url = event["url"] as? String
                if (!url.isNullOrEmpty()) {
                    put(CalendarContract.Events.CUSTOM_APP_URI, url)
                    put(CalendarContract.Events.CUSTOM_APP_PACKAGE, packageName)
                }
            }
            val uri = contentResolver.insert(CalendarContract.Events.CONTENT_URI, values)
            if (uri != null && ContentUris.parseId(uri) > 0) added++
        }
        return added
    }
}
