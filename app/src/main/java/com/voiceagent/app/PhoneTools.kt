package com.voiceagent.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.AlarmClock
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * The "hands" of the agent: every action the AI can take on the phone.
 * Each tool returns a short plain-text result that is sent back to the model.
 *
 * Risky actions (call, SMS) go through [confirm] first, so a mis-heard command
 * can never silently call or message someone.
 */
class PhoneTools(
    context: Context,
    private val confirm: suspend (String) -> Boolean
) {
    private val ctx = context.applicationContext

    private data class Contact(val name: String, val number: String)

    suspend fun run(name: String, input: JSONObject): String = try {
        when (name) {
            "make_call" -> makeCall(input.getString("contact_or_number"))
            "send_sms" -> sendSms(input.getString("contact_or_number"), input.getString("message"))
            "set_alarm" -> setAlarm(
                input.getInt("hour"), input.getInt("minute"), input.optString("label", "")
            )
            "set_timer" -> setTimer(input.getInt("seconds"), input.optString("label", ""))
            "open_app" -> openApp(input.getString("app_name"))
            "add_calendar_event" -> addCalendarEvent(
                input.getString("title"),
                input.getString("start"),
                input.optString("end", "")
            )
            "web_search" -> webSearch(input.getString("query"))
            "navigate" -> navigate(input.getString("place"))
            else -> "Unknown tool: $name"
        }
    } catch (e: Exception) {
        "Failed: ${e.message ?: e.javaClass.simpleName}"
    }

    // ---------- tools ----------

    private suspend fun makeCall(target: String): String {
        val contact = resolve(target) ?: return notFoundMessage(target)
        if (contact is String) return contact
        contact as Contact
        if (!confirm("কল করবো: ${contact.name} (${contact.number})?")) return "User cancelled the call."
        val uri = Uri.parse("tel:${Uri.encode(contact.number)}")
        return if (granted(Manifest.permission.CALL_PHONE)) {
            launch(Intent(Intent.ACTION_CALL, uri))
            "Calling ${contact.name}."
        } else {
            launch(Intent(Intent.ACTION_DIAL, uri))
            "No call permission, so the dialer was opened with ${contact.name}'s number; the user must press call."
        }
    }

    private suspend fun sendSms(target: String, message: String): String {
        val contact = resolve(target) ?: return notFoundMessage(target)
        if (contact is String) return contact
        contact as Contact
        if (!confirm("${contact.name} (${contact.number}) কে এসএমএস পাঠাবো:\n\"$message\"")) {
            return "User cancelled the SMS."
        }
        if (!granted(Manifest.permission.SEND_SMS)) {
            launch(
                Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:${Uri.encode(contact.number)}"))
                    .putExtra("sms_body", message)
            )
            return "No SMS permission, so the messaging app was opened with the text; the user must press send."
        }
        val sms = ctx.getSystemService(SmsManager::class.java)
        sms.sendMultipartTextMessage(contact.number, null, sms.divideMessage(message), null, null)
        return "SMS sent to ${contact.name}."
    }

    private fun setAlarm(hour: Int, minute: Int, label: String): String {
        val intent = Intent(AlarmClock.ACTION_SET_ALARM)
            .putExtra(AlarmClock.EXTRA_HOUR, hour)
            .putExtra(AlarmClock.EXTRA_MINUTES, minute)
            .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
        if (label.isNotBlank()) intent.putExtra(AlarmClock.EXTRA_MESSAGE, label)
        launch(intent)
        return "Alarm set for %02d:%02d.".format(hour, minute)
    }

    private fun setTimer(seconds: Int, label: String): String {
        val intent = Intent(AlarmClock.ACTION_SET_TIMER)
            .putExtra(AlarmClock.EXTRA_LENGTH, seconds)
            .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
        if (label.isNotBlank()) intent.putExtra(AlarmClock.EXTRA_MESSAGE, label)
        launch(intent)
        return "Timer started for $seconds seconds."
    }

    private fun openApp(appName: String): String {
        val pm = ctx.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val matches = pm.queryIntentActivities(launcher, 0).filter {
            it.loadLabel(pm).toString().contains(appName, ignoreCase = true)
        }
        val best = matches.minByOrNull { it.loadLabel(pm).length }
            ?: return "No installed app matches \"$appName\". Try another spelling (English or Bangla name)."
        val intent = pm.getLaunchIntentForPackage(best.activityInfo.packageName)
            ?: return "Could not launch ${best.loadLabel(pm)}."
        launch(intent)
        return "Opened ${best.loadLabel(pm)}."
    }

    private fun addCalendarEvent(title: String, start: String, end: String): String {
        val zone = ZoneId.systemDefault()
        val startMs = LocalDateTime.parse(start).atZone(zone).toInstant().toEpochMilli()
        val endMs = if (end.isNotBlank()) {
            LocalDateTime.parse(end).atZone(zone).toInstant().toEpochMilli()
        } else {
            startMs + 60 * 60 * 1000
        }
        launch(
            Intent(Intent.ACTION_INSERT)
                .setData(CalendarContract.Events.CONTENT_URI)
                .putExtra(CalendarContract.Events.TITLE, title)
                .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMs)
                .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
        )
        return "Calendar opened with the event \"$title\"; the user must press save."
    }

    private fun webSearch(query: String): String {
        launch(Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com/search?q=${Uri.encode(query)}")))
        return "Opened a web search for \"$query\"."
    }

    private fun navigate(place: String): String {
        launch(Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=${Uri.encode(place)}")))
        return "Opened maps for \"$place\"."
    }

    // ---------- helpers ----------

    private fun launch(intent: Intent) {
        ctx.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun granted(permission: String) =
        ContextCompat.checkSelfPermission(ctx, permission) == PackageManager.PERMISSION_GRANTED

    /** Returns a [Contact], a String message for the model (ambiguous), or null (not found). */
    private fun resolve(query: String): Any? {
        val digits = query.count { it.isDigit() }
        if (digits >= 5) return Contact(query, query.filter { it.isDigit() || it == '+' })
        if (!granted(Manifest.permission.READ_CONTACTS)) return null

        val found = mutableListOf<Contact>()
        ctx.contentResolver.query(
            ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
            arrayOf(
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER
            ),
            "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} LIKE ?",
            arrayOf("%$query%"),
            null
        )?.use { c ->
            while (c.moveToNext() && found.size < 8) {
                found += Contact(c.getString(0).orEmpty(), c.getString(1).orEmpty())
            }
        }

        val distinct = found.distinctBy { it.name }
        return when {
            distinct.isEmpty() -> null
            distinct.size == 1 -> distinct.first()
            else -> "Multiple contacts match \"$query\": " +
                distinct.joinToString { it.name } +
                ". Ask the user which one they mean."
        }
    }

    private fun notFoundMessage(query: String) =
        "No contact found for \"$query\" (or contacts permission missing). " +
            "Contact names may be saved in Bangla or English; try the other spelling, or ask the user for the number."

    companion object {
        private fun tool(name: String, description: String, props: JSONObject, required: List<String>) =
            JSONObject()
                .put("name", name)
                .put("description", description)
                .put(
                    "input_schema",
                    JSONObject()
                        .put("type", "object")
                        .put("properties", props)
                        .put("required", JSONArray(required))
                )

        private fun str(desc: String) = JSONObject().put("type", "string").put("description", desc)
        private fun int(desc: String) = JSONObject().put("type", "integer").put("description", desc)

        val specs: JSONArray = JSONArray()
            .put(
                tool(
                    "make_call",
                    "Call a contact or phone number. The user is asked to confirm first.",
                    JSONObject().put("contact_or_number", str("Contact name or phone number")),
                    listOf("contact_or_number")
                )
            )
            .put(
                tool(
                    "send_sms",
                    "Send an SMS to a contact or phone number. The user is asked to confirm first.",
                    JSONObject()
                        .put("contact_or_number", str("Contact name or phone number"))
                        .put("message", str("The text to send")),
                    listOf("contact_or_number", "message")
                )
            )
            .put(
                tool(
                    "set_alarm",
                    "Set an alarm at a clock time (24-hour).",
                    JSONObject()
                        .put("hour", int("Hour 0-23"))
                        .put("minute", int("Minute 0-59"))
                        .put("label", str("Optional label")),
                    listOf("hour", "minute")
                )
            )
            .put(
                tool(
                    "set_timer",
                    "Start a countdown timer.",
                    JSONObject()
                        .put("seconds", int("Duration in seconds"))
                        .put("label", str("Optional label")),
                    listOf("seconds")
                )
            )
            .put(
                tool(
                    "open_app",
                    "Open an installed app by its name.",
                    JSONObject().put("app_name", str("App name, e.g. WhatsApp, Camera, Facebook")),
                    listOf("app_name")
                )
            )
            .put(
                tool(
                    "add_calendar_event",
                    "Open the calendar with a prefilled event. Dates use local time, format YYYY-MM-DDTHH:MM.",
                    JSONObject()
                        .put("title", str("Event title"))
                        .put("start", str("Start, e.g. 2026-12-01T18:00"))
                        .put("end", str("Optional end, same format")),
                    listOf("title", "start")
                )
            )
            .put(
                tool(
                    "web_search",
                    "Open a Google search in the browser.",
                    JSONObject().put("query", str("Search query")),
                    listOf("query")
                )
            )
            .put(
                tool(
                    "navigate",
                    "Open the maps app for a place or address.",
                    JSONObject().put("place", str("Place name or address")),
                    listOf("place")
                )
            )
    }
}
