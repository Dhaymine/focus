"""Idempotently adds the three Android home-screen widgets (Kotlin, XML, manifest)."""
import pathlib
import sys

main = pathlib.Path("android/app/src/main")
if not main.exists():
    sys.exit("android/app/src/main not found")

# ---------------------------------------------------------------- Kotlin
kotlin_dir = main / "kotlin/com/focus/widgets"
kotlin_dir.mkdir(parents=True, exist_ok=True)
(kotlin_dir / "FocusWidgets.kt").write_text(r'''package com.focus.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

private fun resId(c: Context, name: String, type: String): Int =
    c.resources.getIdentifier(name, type, c.packageName)

private fun buildViews(c: Context, header: String, main: String, sub: String): RemoteViews {
    val views = RemoteViews(c.packageName, resId(c, "focus_widget", "layout"))
    views.setTextViewText(resId(c, "widget_header", "id"), header)
    views.setTextViewText(resId(c, "widget_main", "id"), main)
    views.setTextViewText(resId(c, "widget_sub", "id"), sub)
    val launch = c.packageManager.getLaunchIntentForPackage(c.packageName)
    if (launch != null) {
        val pi = PendingIntent.getActivity(
            c, 0, launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        views.setOnClickPendingIntent(resId(c, "widget_root", "id"), pi)
    }
    return views
}

private fun str(p: SharedPreferences, key: String): String = p.getString(key, "") ?: ""

class CountdownWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val title = str(widgetData, "cd_title")
        val target = str(widgetData, "cd_target").toLongOrNull()
        var main = str(widgetData, "cd_empty")
        var sub = ""
        if (title.isNotEmpty() && target != null) {
            val diff = target - System.currentTimeMillis()
            val days = if (diff > 0) diff / 86400000L else 0L
            val hours = if (diff > 0) (diff % 86400000L) / 3600000L else 0L
            val mins = if (diff > 0) (diff % 3600000L) / 60000L else 0L
            main = if (days > 0) {
                "$days ${str(widgetData, "cd_days")} $hours ${str(widgetData, "cd_hours")}"
            } else {
                "$hours ${str(widgetData, "cd_hours")} $mins ${str(widgetData, "cd_mins")}"
            }
            sub = title
        }
        val views = buildViews(context, str(widgetData, "cd_header"), main, sub)
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views)
    }
}

class PomodoroWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val views = buildViews(
            context,
            str(widgetData, "pomo_header"),
            str(widgetData, "pomo_main"),
            str(widgetData, "pomo_sub")
        )
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views)
    }
}

class TasksWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val views = buildViews(
            context,
            str(widgetData, "tasks_header"),
            str(widgetData, "tasks_main"),
            str(widgetData, "tasks_sub")
        )
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views)
    }
}
''')

# ---------------------------------------------------------------- resources
(main / "res/layout").mkdir(parents=True, exist_ok=True)
(main / "res/drawable").mkdir(parents=True, exist_ok=True)
(main / "res/xml").mkdir(parents=True, exist_ok=True)

(main / "res/layout/focus_widget.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/focus_widget_bg"
    android:orientation="vertical"
    android:padding="14dp">

    <TextView
        android:id="@+id/widget_header"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#CCFFFFFF"
        android:textSize="12sp" />

    <TextView
        android:id="@+id/widget_main"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:maxLines="2"
        android:textColor="#FFFFFFFF"
        android:textSize="22sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_sub"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:maxLines="4"
        android:textColor="#E6FFFFFF"
        android:textSize="13sp" />
</LinearLayout>
''')

(main / "res/drawable/focus_widget_bg.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <gradient
        android:angle="45"
        android:endColor="#3D8BFF"
        android:startColor="#7C5CFF" />
    <corners android:radius="20dp" />
</shape>
''')

INFO = '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:initialLayout="@layout/focus_widget"
    android:minHeight="{h}dp"
    android:minWidth="{w}dp"
    android:resizeMode="horizontal|vertical"
    android:updatePeriodMillis="1800000"
    android:widgetCategory="home_screen" />
'''
for name, w, h in [("countdown", 180, 110), ("pomodoro", 180, 110), ("tasks", 250, 150)]:
    (main / f"res/xml/focus_{name}_widget_info.xml").write_text(INFO.format(w=w, h=h))

# ---------------------------------------------------------------- manifest
manifest = main / "AndroidManifest.xml"
text = manifest.read_text()
if "CountdownWidgetProvider" not in text:
    block = ""
    for cls, name in [
        ("CountdownWidgetProvider", "countdown"),
        ("PomodoroWidgetProvider", "pomodoro"),
        ("TasksWidgetProvider", "tasks"),
    ]:
        block += f'''
        <receiver android:name="com.focus.widgets.{cls}" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/focus_{name}_widget_info" />
        </receiver>
'''
    text = text.replace("</application>", block + "    </application>", 1)
    manifest.write_text(text)

print("Android widgets patched")
