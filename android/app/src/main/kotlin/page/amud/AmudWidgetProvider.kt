package page.amud

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

/**
 * The home-screen widgets. Each reads the timeline the app writes
 * (`buildWidgetTimeline` in widget_snapshot.dart): entries that change at
 * each zman and at dawn and sunset, every word already in the reader's
 * language. A widget shows the entry for now and sets an alarm for the next
 * one, so it keeps up while the app is closed; past the timeline's end it
 * asks for the app to be opened rather than show stale times.
 */
abstract class AmudBaseWidget : HomeWidgetProvider() {
    /** The widget's layout. */
    abstract val layout: Int

    /** The alarm's request code, one per kind of widget. */
    abstract val alarm: Int

    /** How often the widget redraws at most, between entries. */
    open val refreshEvery: Long = 30 * 60 * 1000

    /** Fills [views] from [active] (null when the timeline has run out). */
    abstract fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == REFRESH || intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_TIME_CHANGED || intent.action == Intent.ACTION_TIMEZONE_CHANGED) {
            val manager = AppWidgetManager.getInstance(context)
            onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, data: SharedPreferences) {
        val now = System.currentTimeMillis()
        var nextRefresh = now + refreshEvery
        val timeline = try { JSONObject(data.getString("amudTimeline", "{}") ?: "{}") } catch (_: Exception) { JSONObject() }
        val labels = timeline.optJSONObject("labels") ?: JSONObject()
        var active: JSONObject? = null
        if (timeline.optLong("validUntil") > now) {
            val entries = timeline.optJSONArray("entries")
            for (i in 0 until (entries?.length() ?: 0)) {
                val entry = entries!!.getJSONObject(i)
                if (entry.optLong("at") <= now) active = entry
                else { nextRefresh = minOf(nextRefresh, entry.optLong("at")); break }
            }
            nextRefresh = minOf(nextRefresh, timeline.optLong("validUntil"))
        }
        for (id in ids) {
            val views = RemoteViews(context.packageName, layout)
            render(context, views, id, active, labels, now)
            manager.updateAppWidget(id, views)
        }
        if (ids.isNotEmpty()) {
            val pending = PendingIntent.getBroadcast(context, alarm, Intent(context, javaClass).setAction(REFRESH), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) alarms.setAndAllowWhileIdle(AlarmManager.RTC, nextRefresh, pending)
            else alarms.set(AlarmManager.RTC, nextRefresh, pending)
        }
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        val pending = PendingIntent.getBroadcast(context, alarm, Intent(context, javaClass).setAction(REFRESH), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
        if (pending != null) (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
    }

    /** Opens the app at amud://[route]. */
    protected fun open(context: Context, route: String, request: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW; data = Uri.parse("amud://$route")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(context, request, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Sets [text] on [view], hiding the view when there's none. */
    protected fun RemoteViews.text(view: Int, text: String?) {
        setTextViewText(view, text ?: "")
        setViewVisibility(view, if (text.isNullOrEmpty()) View.GONE else View.VISIBLE)
    }

    /** How far [now] is from [start] to [end], out of 1000. */
    protected fun fraction(start: Long, end: Long, now: Long): Int =
        if (end <= start) 0 else (((now - start).toDouble() / (end - start)) * 1000).toInt().coerceIn(0, 1000)

    /** "Open Amud to refresh", in the reader's language once the app has written it. */
    protected fun stale(labels: JSONObject): String = labels.optString("stale").ifEmpty { "Open Amud to refresh" }

    companion object {
        const val REFRESH = "page.amud.WIDGET_REFRESH"
    }
}

/** Today: the date, the day's times on a bar, this time's service and the zmanim. */
class AmudWidgetProvider : AmudBaseWidget() {
    override val layout = R.layout.amud_widget
    override val alarm = 410

    override fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long) {
        views.setTextViewText(R.id.widget_date, active?.optString("hebrewDate") ?: "Amud")
        val holiday = active?.optString("holiday").orEmpty()
        views.setTextViewText(R.id.widget_parsha, if (active == null) stale(labels) else holiday.ifEmpty { active.optString("parsha") })
        val times = active?.optJSONArray("dayTimes")
        val cells = intArrayOf(R.id.day0, R.id.day1, R.id.day2, R.id.day3, R.id.day4)
        for ((i, cell) in cells.withIndex()) {
            val t = times?.optJSONObject(i)
            views.text(cell, t?.let { "${it.optString("label")}\n${it.optString("time")}" })
        }
        if (times != null && times.length() > 1) {
            views.setViewVisibility(R.id.widget_daybar, View.VISIBLE)
            views.setProgressBar(R.id.widget_daybar, 1000, fraction(times.getJSONObject(0).optLong("at"), times.getJSONObject(times.length() - 1).optLong("at"), now), false)
        } else views.setViewVisibility(R.id.widget_daybar, View.GONE)
        val next = active?.optString("nextZman").orEmpty()
        views.text(R.id.widget_zman, if (next.isEmpty()) null else "${labels.optString("nextZman")}: $next · ${active?.optString("nextZmanTime")}")
        views.text(R.id.widget_omer, active?.optString("omerText"))
        views.text(R.id.widget_candles, active?.optString("candleLighting")?.takeIf { it.isNotEmpty() }?.let { "🕯 $it" })
        val service = active?.optString("service").orEmpty()
        views.text(R.id.widget_service, active?.optString("serviceLabel"))
        views.text(R.id.widget_zmanim, labels.optString("zmanim").ifEmpty { null })
        views.text(R.id.widget_location, null)
        views.setOnClickPendingIntent(R.id.widget_root, open(context, "zmanim", id * 10))
        views.setOnClickPendingIntent(R.id.widget_omer, open(context, "pray/omer", id * 10 + 1))
        if (service.isNotEmpty()) views.setOnClickPendingIntent(R.id.widget_service, open(context, "pray/$service", id * 10 + 2))
        views.setOnClickPendingIntent(R.id.widget_zmanim, open(context, "zmanim", id * 10 + 3))
    }
}

/** The next zman: a ring filling toward it and a live countdown inside. */
class NextZmanWidget : AmudBaseWidget() {
    override val layout = R.layout.widget_next_zman
    override val alarm = 411

    // The ring moves on its own only when redrawn.
    override val refreshEvery: Long = 10 * 60 * 1000

    override fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long) {
        val at = active?.optLong("nextZmanAt") ?: 0L
        if (active == null || at <= now) {
            views.setViewVisibility(R.id.widget_countdown, View.GONE)
            views.setProgressBar(R.id.widget_ring, 1000, 0, false)
            views.setTextViewText(R.id.widget_zman, stale(labels))
            views.setTextViewText(R.id.widget_time, "")
        } else {
            views.setViewVisibility(R.id.widget_countdown, View.VISIBLE)
            // Counts down by itself, between redraws.
            views.setChronometer(R.id.widget_countdown, SystemClock.elapsedRealtime() + (at - now), null, true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) views.setChronometerCountDown(R.id.widget_countdown, true)
            val from = active.optLong("prevZmanAt", now)
            views.setProgressBar(R.id.widget_ring, 1000, fraction(from, at, now), false)
            views.setTextViewText(R.id.widget_zman, active.optString("nextZman"))
            views.setTextViewText(R.id.widget_time, active.optString("nextZmanTime"))
        }
        views.setOnClickPendingIntent(R.id.widget_root, open(context, "zmanim", id * 10))
    }
}

/** Shabbat: when to light candles and when Shabbat ends. */
class ShabbatWidget : AmudBaseWidget() {
    override val layout = R.layout.widget_shabbat
    override val alarm = 412

    override fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long) {
        val candles = active?.optString("candleLighting").orEmpty()
        views.setTextViewText(R.id.widget_candles, if (active == null) stale(labels) else if (candles.isEmpty()) labels.optString("shabbat") else "${labels.optString("candles")} · $candles")
        val havdalah = active?.optString("havdalahTime").orEmpty()
        views.text(R.id.widget_havdalah, if (havdalah.isEmpty()) null else "${labels.optString("havdalah")} · $havdalah")
        views.text(R.id.widget_parsha, active?.let { it.optString("holiday").ifEmpty { it.optString("parsha") } })
        views.setOnClickPendingIntent(R.id.widget_root, open(context, "zmanim", id * 10))
    }
}

/** The Omer while it's counted, tapping to count; otherwise the days to the next holiday. */
class OmerWidget : AmudBaseWidget() {
    override val layout = R.layout.widget_omer
    override val alarm = 413

    override fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long) {
        val omer = active?.optInt("omer") ?: 0
        if (omer > 0) {
            views.setTextViewText(R.id.widget_label, labels.optString("omer"))
            views.setTextViewText(R.id.widget_value, active?.optString("omerText"))
            views.setOnClickPendingIntent(R.id.widget_root, open(context, "pray/omer", id * 10))
        } else {
            views.setTextViewText(R.id.widget_label, active?.optString("hebrewDate") ?: "Amud")
            views.setTextViewText(R.id.widget_value, if (active == null) stale(labels) else active.optString("countdown"))
            views.setOnClickPendingIntent(R.id.widget_root, open(context, "calendar", id * 10))
        }
    }
}

/** Today's learning: the schedules chosen in the app. */
class LearningWidget : AmudBaseWidget() {
    override val layout = R.layout.widget_learning
    override val alarm = 414

    override fun render(context: Context, views: RemoteViews, id: Int, active: JSONObject?, labels: JSONObject, now: Long) {
        views.setTextViewText(R.id.widget_label, labels.optString("learning").ifEmpty { "Amud" })
        val learning = active?.optJSONArray("learning")
        val rows = arrayOf(R.id.learn0_title to R.id.learn0, R.id.learn1_title to R.id.learn1, R.id.learn2_title to R.id.learn2)
        for ((i, row) in rows.withIndex()) {
            val item = learning?.optJSONObject(i)
            views.text(row.first, item?.optString("title"))
            views.text(row.second, if (i == 0 && active == null) stale(labels) else item?.optString("text"))
        }
        views.setOnClickPendingIntent(R.id.widget_root, open(context, "learning", id * 10))
    }
}
