"""Idempotently adds the FOCUS app-blocking VPN service and the MainActivity channel."""
import pathlib
import re
import sys

main = pathlib.Path("android/app/src/main")
if not main.exists():
    sys.exit("android/app/src/main not found")

# ------------------------------------------------------------ VpnService
kt_dir = main / "kotlin/com/focus/blocking"
kt_dir.mkdir(parents=True, exist_ok=True)
(kt_dir / "FocusVpnService.kt").write_text(r'''package com.focus.blocking

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import java.io.FileInputStream

/**
 * Local VPN used only to block apps. Packets of the selected apps are routed into
 * the tunnel and dropped. Nothing is inspected, stored or forwarded.
 */
class FocusVpnService : VpnService() {
    companion object {
        const val ACTION_APPLY = "com.focus.blocking.APPLY"
        const val ACTION_EVALUATE = "com.focus.blocking.EVALUATE"
        const val PREFS = "focus_blocking"

        @Volatile
        var established = false
    }

    private val handler = Handler(Looper.getMainLooper())
    private var iface: ParcelFileDescriptor? = null
    private var packages: List<String> = emptyList()
    private var windows: List<LongArray> = emptyList()
    private val evaluator = Runnable { evaluate() }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent != null && intent.action == ACTION_APPLY) {
            packages = intent.getStringArrayListExtra("packages") ?: arrayListOf()
            val flat = intent.getLongArrayExtra("windows") ?: LongArray(0)
            windows = flat.toList().chunked(2)
                .filter { it.size == 2 }
                .map { longArrayOf(it[0], it[1]) }
            save()
        } else {
            load()
        }
        evaluate()
        return START_STICKY
    }

    private fun save() {
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("packages", packages.joinToString("\n"))
            .putString("windows", windows.joinToString(",") { "${it[0]}:${it[1]}" })
            .apply()
    }

    private fun load() {
        val p = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        packages = (p.getString("packages", "") ?: "").split("\n").filter { it.isNotEmpty() }
        windows = (p.getString("windows", "") ?: "").split(",")
            .mapNotNull {
                val parts = it.split(":")
                val s = parts.getOrNull(0)?.toLongOrNull()
                val e = parts.getOrNull(1)?.toLongOrNull()
                if (s != null && e != null) longArrayOf(s, e) else null
            }
    }

    private fun isInstalled(pkg: String): Boolean = try {
        packageManager.getApplicationInfo(pkg, 0)
        true
    } catch (e: Exception) {
        false
    }

    private fun evaluate() {
        handler.removeCallbacks(evaluator)
        val now = System.currentTimeMillis()
        windows = windows.filter { it[1] > now }
        val valid = packages.filter { it != packageName && isInstalled(it) }
        if (valid.isEmpty() || windows.isEmpty()) {
            shutdown()
            return
        }
        save()
        val current = windows.firstOrNull { it[0] <= now && now < it[1] }
        val nextAt: Long
        if (current != null) {
            if (!establish(valid)) {
                handler.postDelayed(evaluator, 5000L)
                return
            }
            nextAt = current[1]
        } else {
            closeInterface()
            nextAt = windows.minOf { it[0] }
        }
        handler.postDelayed(evaluator, maxOf(nextAt - now, 0L) + 200L)
        scheduleAlarm(nextAt + 200L)
    }

    private fun establish(valid: List<String>): Boolean {
        if (iface != null) return true
        val b = Builder()
        b.setSession("FOCUS")
        b.addAddress("10.8.0.2", 32)
        b.addRoute("0.0.0.0", 0)
        try {
            b.addAddress("fd00:8::2", 128)
            b.addRoute("::", 0)
        } catch (e: Exception) {
            // IPv6 not available; IPv4 blocking still works.
        }
        var added = 0
        for (p in valid) {
            try {
                b.addAllowedApplication(p)
                added++
            } catch (e: Exception) {
                // Package vanished; skip it.
            }
        }
        // With no allowed application every app would be routed into the tunnel.
        if (added == 0) return false
        b.setBlocking(true)
        val fd = try {
            b.establish()
        } catch (e: Exception) {
            null
        } ?: return false
        iface = fd
        established = true
        val t = Thread { drain(fd) }
        t.isDaemon = true
        t.start()
        return true
    }

    /** Reads and discards every packet: this is the actual blocking. */
    private fun drain(fd: ParcelFileDescriptor) {
        try {
            val input = FileInputStream(fd.fileDescriptor)
            val buf = ByteArray(32767)
            while (true) {
                if (input.read(buf) < 0) break
            }
        } catch (e: Exception) {
            // Interface closed.
        }
    }

    private fun closeInterface() {
        try {
            iface?.close()
        } catch (e: Exception) {
            // Already closed.
        }
        iface = null
        established = false
    }

    private fun alarmIntent(): PendingIntent {
        val i = Intent(this, FocusVpnService::class.java).setAction(ACTION_EVALUATE)
        return PendingIntent.getService(
            this, 7, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun scheduleAlarm(atMs: Long) {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, alarmIntent())
        } catch (e: Exception) {
            // The handler timer still works while the process is awake.
        }
    }

    private fun cancelAlarm() {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(alarmIntent())
        } catch (e: Exception) {
            // Nothing to cancel.
        }
    }

    private fun shutdown() {
        handler.removeCallbacks(evaluator)
        cancelAlarm()
        closeInterface()
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        stopSelf()
    }

    override fun onRevoke() {
        shutdown()
        super.onRevoke()
    }

    override fun onDestroy() {
        handler.removeCallbacks(evaluator)
        cancelAlarm()
        closeInterface()
        super.onDestroy()
    }
}
''')

# ------------------------------------------------------------ MainActivity
candidates = list(main.rglob("MainActivity.kt"))
if not candidates:
    for p in sorted(main.rglob("*")):
        print(p)
    sys.exit("MainActivity.kt not found")
activity = candidates[0]
current = activity.read_text()
if "FOCUS_BLOCKING" not in current:
    m = re.search(r"^package\s+([\w.]+)", current, re.M)
    if not m:
        sys.exit("package line not found in MainActivity.kt")
    template = r'''package __PKG__

// FOCUS_BLOCKING
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.VpnService
import com.focus.blocking.FocusVpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "focus/blocking"
    private val vpnRequest = 4711
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(VpnService.prepare(this) == null)
                    "requestPermission" -> requestVpn(result)
                    "installedApps" -> loadApps(result)
                    "apply" -> applyBlock(
                        call.argument<List<String>>("packages"),
                        call.argument<List<Number>>("windows"),
                        result
                    )
                    "stop" -> stopBlock(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestVpn(result: MethodChannel.Result) {
        try {
            val intent = VpnService.prepare(this)
            if (intent == null) {
                result.success(true)
                return
            }
            pending?.success(false)
            pending = result
            startActivityForResult(intent, vpnRequest)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == vpnRequest) {
            pending?.success(resultCode == Activity.RESULT_OK)
            pending = null
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun loadApps(result: MethodChannel.Result) {
        Thread {
            try {
                val pm = packageManager
                val list = pm.getInstalledApplications(0)
                    .filter { it.packageName != packageName && pm.getLaunchIntentForPackage(it.packageName) != null }
                    .map { mapOf("package" to it.packageName, "name" to pm.getApplicationLabel(it).toString()) }
                    .sortedBy { (it["name"] as String).lowercase() }
                runOnUiThread { result.success(list) }
            } catch (e: Exception) {
                runOnUiThread { result.error("apps", e.message, null) }
            }
        }.start()
    }

    private fun applyBlock(pk: List<String>?, w: List<Number>?, result: MethodChannel.Result) {
        try {
            val i = Intent(this, FocusVpnService::class.java).setAction(FocusVpnService.ACTION_APPLY)
            i.putStringArrayListExtra("packages", ArrayList(pk ?: emptyList()))
            i.putExtra("windows", (w ?: emptyList()).map { it.toLong() }.toLongArray())
            startService(i)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun stopBlock(result: MethodChannel.Result) {
        try {
            getSharedPreferences(FocusVpnService.PREFS, Context.MODE_PRIVATE).edit().clear().apply()
            stopService(Intent(this, FocusVpnService::class.java))
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }
}
'''
    activity.write_text(template.replace("__PKG__", m.group(1)))

# ------------------------------------------------------------ manifest
manifest = main / "AndroidManifest.xml"
text = manifest.read_text()
if "QUERY_ALL_PACKAGES" not in text:
    perm = '    <uses-permission android:name="android.permission.QUERY_ALL_PACKAGES"/>\n'
    text = text.replace("<application", perm + "    <application", 1)
if "FocusVpnService" not in text:
    service = '''
        <service
            android:name="com.focus.blocking.FocusVpnService"
            android:exported="false"
            android:permission="android.permission.BIND_VPN_SERVICE">
            <intent-filter>
                <action android:name="android.net.VpnService" />
            </intent-filter>
        </service>
'''
    text = text.replace("</application>", service + "    </application>", 1)
manifest.write_text(text)
print("Android focus mode patched")
