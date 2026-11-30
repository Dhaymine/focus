"""Idempotently adds the FOCUS blocking services (Android):
 - FocusVpnService: local VPN, apps mode (drop packets) or DNS mode (block websites)
 - FocusLockService: accessibility service that sends you Home when a locked app opens
 - MainActivity MethodChannel "focus/blocking"
"""
import pathlib
import re
import sys

main = pathlib.Path("android/app/src/main")
if not main.exists():
    sys.exit("android/app/src/main not found")

kt = main / "kotlin/com/focus/blocking"
kt.mkdir(parents=True, exist_ok=True)

(kt / "FocusPlan.kt").write_text(r'''package com.focus.blocking

import org.json.JSONArray

class Seg(
    val start: Long,
    val end: Long,
    val apps: List<String>,
    val sites: List<String>,
    val extra: List<String>,
    val lock: Boolean
)

object FocusPlan {
    const val PREFS = "focus_blocking"

    private fun strings(a: JSONArray?): List<String> =
        if (a == null) emptyList() else (0 until a.length()).map { a.getString(it) }

    fun parse(json: String): List<Seg> = try {
        val arr = JSONArray(json)
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            Seg(
                o.getLong("s"),
                o.getLong("e"),
                strings(o.optJSONArray("p")),
                strings(o.optJSONArray("w")),
                strings(o.optJSONArray("l")),
                o.optBoolean("k", false)
            )
        }
    } catch (e: Exception) {
        emptyList()
    }
}
''')

(kt / "FocusLockService.kt").write_text(r'''package com.focus.blocking

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.view.accessibility.AccessibilityEvent
import android.widget.Toast

/**
 * Sends you to the home screen when a locked app comes to the front.
 * It only looks at the package name of the front window, never at its content.
 */
class FocusLockService : AccessibilityService() {
    private var raw = ""
    private var segs: List<Seg> = emptyList()
    private var lastToast = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return
        val prefs = getSharedPreferences(FocusPlan.PREFS, Context.MODE_PRIVATE)
        val current = prefs.getString("plan", "[]") ?: "[]"
        if (current != raw) {
            raw = current
            segs = FocusPlan.parse(current)
        }
        val now = System.currentTimeMillis()
        val seg = segs.firstOrNull { it.start <= now && now < it.end } ?: return
        val locked = pkg in seg.extra || (seg.lock && pkg in seg.apps)
        if (!locked) return
        performGlobalAction(GLOBAL_ACTION_HOME)
        if (now - lastToast > 1500L) {
            lastToast = now
            val msg = prefs.getString("msg", "") ?: ""
            if (msg.isNotEmpty()) Toast.makeText(this, msg, Toast.LENGTH_SHORT).show()
        }
    }

    override fun onInterrupt() {}
}
''')

(kt / "FocusVpnService.kt").write_text(r'''package com.focus.blocking

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Local VPN used only to block. One mode at a time:
 *  - apps: packets of the selected apps are routed into the tunnel and dropped
 *  - dns: only DNS queries are routed here; blocked domains get "not found",
 *    the rest is forwarded to 1.1.1.1 / 8.8.8.8. Nothing is stored.
 * The plan (list of time segments) is read from SharedPreferences.
 */
class FocusVpnService : VpnService() {
    companion object {
        const val ACTION_APPLY = "com.focus.blocking.APPLY"
        const val ACTION_EVALUATE = "com.focus.blocking.EVALUATE"
        const val DNS_ADDR = "10.8.0.1"
        const val TUN_ADDR = "10.8.0.2"
    }

    private val handler = Handler(Looper.getMainLooper())
    private var iface: ParcelFileDescriptor? = null
    private var modeSig: String? = null
    private var pool: ExecutorService? = null
    private val evaluator = Runnable { evaluate() }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        evaluate()
        return START_STICKY
    }

    private fun isInstalled(pkg: String): Boolean = try {
        packageManager.getApplicationInfo(pkg, 0)
        true
    } catch (e: Exception) {
        false
    }

    private fun evaluate() {
        handler.removeCallbacks(evaluator)
        val prefs = getSharedPreferences(FocusPlan.PREFS, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val segments = FocusPlan.parse(prefs.getString("plan", "[]") ?: "[]").filter { it.end > now }
        if (segments.isEmpty()) {
            shutdown()
            return
        }
        val cur = segments.firstOrNull { it.start <= now && now < it.end }
        val nextAt: Long
        if (cur == null) {
            closeInterface()
            nextAt = segments.minOf { it.start }
        } else {
            val apps = cur.apps.filter { it != packageName && isInstalled(it) }
            val ok = when {
                cur.sites.isNotEmpty() && (cur.lock || apps.isEmpty()) -> establishDns(cur.sites)
                apps.isNotEmpty() -> establishApps(apps)
                else -> {
                    closeInterface()
                    true
                }
            }
            if (!ok) {
                handler.postDelayed(evaluator, 5000L)
                return
            }
            nextAt = cur.end
        }
        handler.postDelayed(evaluator, maxOf(nextAt - now, 0L) + 200L)
        scheduleAlarm(nextAt + 200L)
    }

    // ------------------------------------------------------------ apps mode

    private fun establishApps(valid: List<String>): Boolean {
        val sig = "A:" + valid.sorted().joinToString("|")
        if (iface != null && modeSig == sig) return true
        closeInterface()
        val b = Builder()
        b.setSession("FOCUS")
        b.addAddress(TUN_ADDR, 32)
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
        modeSig = sig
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

    // ------------------------------------------------------------- DNS mode

    private fun establishDns(sites: List<String>): Boolean {
        val sig = "D:" + sites.sorted().joinToString("|")
        if (iface != null && modeSig == sig) return true
        closeInterface()
        val b = Builder()
        b.setSession("FOCUS")
        b.setMtu(1500)
        b.addAddress(TUN_ADDR, 32)
        b.addDnsServer(DNS_ADDR)
        b.addRoute(DNS_ADDR, 32)
        b.setBlocking(true)
        val fd = try {
            b.establish()
        } catch (e: Exception) {
            null
        } ?: return false
        iface = fd
        modeSig = sig
        val p = Executors.newFixedThreadPool(4)
        pool = p
        val t = Thread { dnsLoop(fd, sites, p) }
        t.isDaemon = true
        t.start()
        return true
    }

    private fun dnsLoop(fd: ParcelFileDescriptor, sites: List<String>, p: ExecutorService) {
        try {
            val input = FileInputStream(fd.fileDescriptor)
            val output = FileOutputStream(fd.fileDescriptor)
            val buf = ByteArray(32767)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                if (n < 40) continue
                val pkt = buf.copyOf(n)
                try {
                    p.execute { handleQuery(pkt, output, sites) }
                } catch (e: Exception) {
                    // Pool closed.
                }
            }
        } catch (e: Exception) {
            // Interface closed.
        }
    }

    private fun u16(b: ByteArray, o: Int): Int =
        ((b[o].toInt() and 0xff) shl 8) or (b[o + 1].toInt() and 0xff)

    private fun handleQuery(pkt: ByteArray, out: FileOutputStream, sites: List<String>) {
        try {
            if (((pkt[0].toInt() and 0xff) shr 4) != 4) return
            val ihl = (pkt[0].toInt() and 0x0f) * 4
            if (pkt.size < ihl + 8 + 12) return
            if ((pkt[9].toInt() and 0xff) != 17) return
            if (u16(pkt, ihl + 2) != 53) return
            val total = minOf(u16(pkt, 2), pkt.size)
            val dnsLen = total - ihl - 8
            if (dnsLen < 12) return
            val query = pkt.copyOfRange(ihl + 8, ihl + 8 + dnsLen)

            var i = 12
            val sb = StringBuilder()
            while (i < query.size) {
                val l = query[i].toInt() and 0xff
                if (l == 0) {
                    i++
                    break
                }
                if ((l and 0xc0) != 0) return
                if (i + 1 + l > query.size) return
                if (sb.isNotEmpty()) sb.append('.')
                sb.append(String(query, i + 1, l, Charsets.ISO_8859_1).lowercase())
                i += 1 + l
            }
            val qEnd = i + 4
            if (qEnd > query.size) return
            val name = sb.toString()
            val blocked = sites.any { name == it || name.endsWith("." + it) }

            val reply = if (blocked) refuse(query, qEnd) else forward(query)
            if (reply == null) return
            val srcIp = pkt.copyOfRange(12, 16)
            val dstIp = pkt.copyOfRange(16, 20)
            val srcPort = u16(pkt, ihl)
            val resp = buildUdp(dstIp, srcIp, 53, srcPort, reply)
            synchronized(out) { out.write(resp) }
        } catch (e: Exception) {
            // A bad packet is simply ignored.
        }
    }

    /** "Name does not exist" answer, built from the question only. */
    private fun refuse(query: ByteArray, qEnd: Int): ByteArray {
        val r = query.copyOf(qEnd)
        r[2] = (0x80 or (query[2].toInt() and 0x01)).toByte()
        r[3] = 0x83.toByte()
        r[6] = 0
        r[7] = 0
        r[8] = 0
        r[9] = 0
        r[10] = 0
        r[11] = 0
        return r
    }

    private fun forward(query: ByteArray): ByteArray? {
        for (server in arrayOf("1.1.1.1", "8.8.8.8")) {
            var s: DatagramSocket? = null
            try {
                s = DatagramSocket()
                protect(s)
                s.soTimeout = 3000
                s.send(DatagramPacket(query, query.size, InetAddress.getByName(server), 53))
                val buf = ByteArray(4096)
                val rp = DatagramPacket(buf, buf.size)
                s.receive(rp)
                return buf.copyOf(rp.length)
            } catch (e: Exception) {
                // Try the next server.
            } finally {
                s?.close()
            }
        }
        return null
    }

    private fun buildUdp(src: ByteArray, dst: ByteArray, sp: Int, dp: Int, payload: ByteArray): ByteArray {
        val len = 20 + 8 + payload.size
        val p = ByteArray(len)
        p[0] = 0x45.toByte()
        p[2] = (len shr 8).toByte()
        p[3] = len.toByte()
        p[6] = 0x40.toByte()
        p[8] = 64
        p[9] = 17
        System.arraycopy(src, 0, p, 12, 4)
        System.arraycopy(dst, 0, p, 16, 4)
        var sum = 0
        for (k in 0 until 20 step 2) {
            sum += ((p[k].toInt() and 0xff) shl 8) or (p[k + 1].toInt() and 0xff)
        }
        while ((sum shr 16) != 0) sum = (sum and 0xffff) + (sum shr 16)
        val ck = sum.inv() and 0xffff
        p[10] = (ck shr 8).toByte()
        p[11] = ck.toByte()
        p[20] = (sp shr 8).toByte()
        p[21] = sp.toByte()
        p[22] = (dp shr 8).toByte()
        p[23] = dp.toByte()
        val ul = 8 + payload.size
        p[24] = (ul shr 8).toByte()
        p[25] = ul.toByte()
        System.arraycopy(payload, 0, p, 28, payload.size)
        return p
    }

    // ---------------------------------------------------------------- common

    private fun closeInterface() {
        try {
            pool?.shutdownNow()
        } catch (e: Exception) {
            // Already stopped.
        }
        pool = null
        try {
            iface?.close()
        } catch (e: Exception) {
            // Already closed.
        }
        iface = null
        modeSig = null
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
        getSharedPreferences(FocusPlan.PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        stopSelf()
    }

    override fun onRevoke() {
        handler.removeCallbacks(evaluator)
        cancelAlarm()
        closeInterface()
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
if "FOCUS_BLOCKING_V3" not in current:
    m = re.search(r"^package\s+([\w.]+)", current, re.M)
    if not m:
        sys.exit("package line not found in MainActivity.kt")
    template = r'''package __PKG__

// FOCUS_BLOCKING_V3
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.provider.Settings
import com.focus.blocking.FocusPlan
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
                    "apply" -> applyBlock(call.argument<String>("plan"), call.argument<String>("msg"), result)
                    "stop" -> stopBlock(result)
                    "lockReady" -> result.success(lockEnabled())
                    "openLockSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun lockEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        return enabled.split(":").any { it.contains("FocusLockService") }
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

    private fun applyBlock(plan: String?, msg: String?, result: MethodChannel.Result) {
        try {
            getSharedPreferences(FocusPlan.PREFS, Context.MODE_PRIVATE).edit()
                .putString("plan", plan ?: "[]")
                .putString("msg", msg ?: "")
                .apply()
            // The app lock works without the VPN; the VPN only starts when allowed.
            if (VpnService.prepare(this) == null) {
                val i = Intent(this, FocusVpnService::class.java).setAction(FocusVpnService.ACTION_APPLY)
                startService(i)
            }
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun stopBlock(result: MethodChannel.Result) {
        try {
            getSharedPreferences(FocusPlan.PREFS, Context.MODE_PRIVATE).edit().clear().apply()
            stopService(Intent(this, FocusVpnService::class.java))
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }
}
'''
    activity.write_text(template.replace("__PKG__", m.group(1)))

# ------------------------------------------------------------ resources
(main / "res/xml").mkdir(parents=True, exist_ok=True)
(main / "res/values").mkdir(parents=True, exist_ok=True)
(main / "res/xml/focus_lock_config.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:accessibilityEventTypes="typeWindowStateChanged"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:canRetrieveWindowContent="false"
    android:description="@string/focus_lock_desc"
    android:notificationTimeout="100" />
''')
(main / "res/values/focus_lock_strings.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="focus_lock_label">FOCUS app lock</string>
    <string name="focus_lock_desc">Locks the apps you chose in FOCUS while a block is active. It only checks which app is in front and reads no screen content.</string>
</resources>
''')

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
if "FocusLockService" not in text:
    lock = '''
        <service
            android:name="com.focus.blocking.FocusLockService"
            android:exported="false"
            android:label="@string/focus_lock_label"
            android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
            <intent-filter>
                <action android:name="android.accessibilityservice.AccessibilityService" />
            </intent-filter>
            <meta-data
                android:name="android.accessibilityservice"
                android:resource="@xml/focus_lock_config" />
        </service>
'''
    text = text.replace("</application>", lock + "    </application>", 1)
manifest.write_text(text)
print("Android focus mode patched")
