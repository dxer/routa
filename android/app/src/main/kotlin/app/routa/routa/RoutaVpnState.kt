package app.routa.routa

import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.TileService
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.RandomAccessFile

/// Cross-process VPN start options (per-app routing + notification display).
data class VpnOptions(
    val perAppMode: String = "off",
    val perAppList: List<String> = emptyList(),
    val nodeName: String = "",
    val language: String = "zh",
    val proxyMode: String = "rule",
    val notifyShowSpeed: Boolean = true,
    val notifyShowNode: Boolean = true,
    val clashApiPort: Int = 9090,
    val clashApiSecret: String = "",
)

/// Shared VPN status snapshot.
///
/// When [RoutaVpnService] runs in its own `:vpn` process this object is no
/// longer shared in memory between the UI process and the VPN process, so the
/// snapshot is persisted to a tiny JSON file and pushed with an explicit
/// package-scoped broadcast whenever it changes. The UI process syncs from disk
/// on cold start (and in the broadcast receiver while alive).
object RoutaVpnState {
    const val ACTION_STATE_CHANGED = "app.routa.routa.VPN_STATE_CHANGED"
    const val ACTION_MODE_CHANGED = "app.routa.routa.ACTION_MODE_CHANGED"
    const val ACTION_NETWORK_CHANGED = "app.routa.routa.ACTION_NETWORK_CHANGED"
    const val EXTRA_PROXY_MODE = "proxy_mode"
    const val EXTRA_NEEDS_RELOAD = "needs_reload"
    const val BUNDLED_CORE_VERSION = "1.15.0-beta.1.h5"
    private const val STATE_FILE = "vpn_state.json"
    private const val OPTIONS_FILE = "vpn_options.json"
    private const val RULE_ROUTE_FILE = "rule_route_snapshot.json"
    private const val RESTART_FILE = "vpn_restart_guard.json"
    private const val RESTART_WINDOW_MS = 60_000L

    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var appContext: Context? = null

    @Volatile
    var status: String = "disconnected"
        private set

    @Volatile
    var lastError: String? = null
        private set

    @Volatile
    var coreVersion: String = BUNDLED_CORE_VERSION

    @Volatile
    var activeNodeName: String = ""

    @Volatile
    var connectedAtEpochMs: Long? = null
        private set

    @Volatile
    var eventSink: EventChannel.EventSink? = null

    // Cached from the options/state files so snapshot() never performs file
    // I/O or takes the cross-process options lock on the caller (often main)
    // thread. State broadcasts update these via syncFromDisk().
    @Volatile
    private var cachedProxyMode: String = "rule"

    @Volatile
    private var cachedClashApiPort: Int = 9090

    fun bindContext(context: Context) {
        appContext = context.applicationContext
        syncFromDisk(context)
        // The options file is authoritative for proxy mode/API port (written
        // by both the UI and :vpn processes under a lock). Prime the cache
        // once per process; snapshots afterwards stay in memory.
        readVpnOptions(appContext)
    }

    private fun stateFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, STATE_FILE)
    }

    /// Reloads the latest snapshot written by the `:vpn` process.
    fun syncFromDisk(context: Context? = appContext) {
        val ctx = context ?: appContext ?: return
        synchronized(this) {
            val file = stateFile(ctx)
            val backup = File(file.parentFile, "$STATE_FILE.bak")
            if (!file.exists() && backup.exists()) backup.renameTo(file)
            if (!file.exists()) return
            try {
                val json = JSONObject(file.readText())
                status = json.optString("status", status)
                lastError = if (json.has("error") && !json.isNull("error")) {
                    json.optString("error")
                } else {
                    null
                }
                // Only trust a version that matches this APK's bundled core;
                // ignore stale values such as "unknown" left by old builds.
                val storedVersion = json.optString("coreVersion", "").trim()
                if (storedVersion == BUNDLED_CORE_VERSION) {
                    coreVersion = storedVersion
                }
                activeNodeName = json.optString("activeNodeName", activeNodeName)
                connectedAtEpochMs = if (json.has("connectedAt") && !json.isNull("connectedAt")) {
                    json.optLong("connectedAt")
                } else {
                    null
                }
                val storedMode = json.optString("proxyMode", "").trim()
                if (storedMode.isNotEmpty()) cachedProxyMode = storedMode
                val storedPort = json.optInt("clashApiPort", 0)
                if (storedPort in 1024..65535) cachedClashApiPort = storedPort
            } catch (_: Throwable) {
            }
        }
    }

    /// Clears stale "connected/connecting" state left behind after a force-stop
    /// or process kill. Only resets when the `:vpn` process is definitively gone.
    fun normalizeStale(context: Context? = appContext) {
        val ctx = context ?: appContext ?: return
        syncFromDisk(ctx)
        val current = status
        if (current != "connected" && current != "connecting" && current != "disconnecting") return
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return
        val processes = am.runningAppProcesses ?: return
        val vpnProcess = "${ctx.packageName}:vpn"
        val alive = processes.any { it.processName == vpnProcess }
        if (!alive) {
            status = "disconnected"
            lastError = null
            connectedAtEpochMs = null
            persist(ctx)
        }
    }

    private fun atomicWrite(file: File, text: String) {
        val tmp = File(file.parentFile, "${file.name}.tmp")
        val backup = File(file.parentFile, "${file.name}.bak")
        tmp.writeText(text)
        if (backup.exists()) backup.delete()
        if (file.exists()) file.renameTo(backup)
        if (!tmp.renameTo(file)) {
            if (!file.exists() && backup.exists()) backup.renameTo(file)
            throw IllegalStateException("Unable to replace ${file.name}")
        }
        if (backup.exists()) backup.delete()
    }

    private fun persist(ctx: Context) {
        synchronized(this) {
            try {
                val file = stateFile(ctx)
                val json = JSONObject()
                    .put("status", status)
                    .put("error", lastError ?: JSONObject.NULL)
                    .put("coreVersion", coreVersion)
                    .put("activeNodeName", activeNodeName)
                    .put("connectedAt", connectedAtEpochMs ?: JSONObject.NULL)
                    .put("proxyMode", cachedProxyMode)
                    .put("clashApiPort", cachedClashApiPort)
                atomicWrite(file, json.toString())
            } catch (_: Throwable) {
            }
        }
    }

    /// Persists the real version reported by the running libbox and notifies
    /// the UI process, without waiting for the next VPN status transition.
    fun updateCoreVersion(context: Context, version: String) {
        val normalized = version.trim()
        if (normalized.isEmpty() || normalized.equals("unknown", ignoreCase = true) ||
            normalized == "hiddify-v5"
        ) {
            return
        }
        if (normalized == coreVersion) return
        coreVersion = normalized
        val ctx = context.applicationContext
        persist(ctx)
        val intent = Intent(ACTION_STATE_CHANGED).setPackage(ctx.packageName)
        ctx.sendBroadcast(intent)
        notifyLocalListeners()
    }

    /// Called by [RoutaVpnService] (in the `:vpn` process) on every status change.
    fun update(newStatus: String, error: String? = null) {
        if (newStatus == "connected") {
            if (connectedAtEpochMs == null) {
                connectedAtEpochMs = System.currentTimeMillis()
            }
        } else {
            connectedAtEpochMs = null
        }
        status = newStatus
        lastError = error
        val ctx = appContext
        if (ctx != null) {
            persist(ctx)
            val intent = Intent(ACTION_STATE_CHANGED).setPackage(ctx.packageName)
            ctx.sendBroadcast(intent)
        }
        applyLocal()
    }

    /// Pushes the current snapshot to the Flutter event sink in this process
    /// (no-op in the `:vpn` process where no engine is attached).
    fun notifyLocalListeners() {
        applyLocal()
    }

    private fun applyLocal() {
        val payload = snapshot()
        mainHandler.post {
            eventSink?.success(payload)
            try {
                val ctx = appContext
                if (ctx != null) {
                    TileService.requestListeningState(
                        ctx,
                        ComponentName(ctx, RoutaTileService::class.java),
                    )
                }
            } catch (_: Throwable) {
            }
        }
    }

    fun snapshot(): Map<String, Any?> = mapOf(
        "status" to status,
        "error" to lastError,
        "coreVersion" to coreVersion,
        "connectedAt" to connectedAtEpochMs,
        "activeNodeName" to activeNodeName,
        "proxyMode" to cachedProxyMode,
        // The :vpn process may have moved the internal Clash API off a
        // taken port; the UI client must follow the actual port.
        "clashApiPort" to cachedClashApiPort,
    )

    fun lastConfigFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, "config.json")
    }

    fun ruleRouteSnapshotFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, RULE_ROUTE_FILE)
    }

    private fun optionsFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, OPTIONS_FILE)
    }

    private fun restartFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, RESTART_FILE)
    }

    /// Counts Android's sticky restarts inside a short window. Used on older
    /// Android versions without ApplicationExitInfo so a repeatedly crashing
    /// process cannot loop forever in the background.
    fun registerSystemRestart(context: Context): Int {
        val ctx = context.applicationContext
        synchronized(this) {
            return try {
                val now = System.currentTimeMillis()
                val file = restartFile(ctx)
                var first = now
                var count = 0
                if (file.exists()) {
                    val json = JSONObject(file.readText())
                    val stamp = json.optLong("stamp", 0L)
                    val prev = json.optInt("count", 0)
                    if (stamp > 0L && now >= stamp && now - stamp <= RESTART_WINDOW_MS) {
                        first = stamp
                        count = prev.coerceAtLeast(0)
                    }
                }
                count += 1
                if (count == 1) first = now
                atomicWrite(
                    file,
                    JSONObject().put("stamp", first).put("count", count).toString(),
                )
                count
            } catch (_: Throwable) {
                1
            }
        }
    }

    fun resetRestartGuard(context: Context? = appContext) {
        val ctx = context ?: appContext ?: return
        synchronized(this) {
            try {
                val file = restartFile(ctx)
                if (file.exists()) file.delete()
            } catch (_: Throwable) {
            }
        }
    }

    private fun optionsLockFile(context: Context): File {
        val dir = File(context.filesDir, "routa/runtime")
        if (!dir.exists()) dir.mkdirs()
        return File(dir, "$OPTIONS_FILE.lock")
    }

    private fun <T> withOptionsLock(context: Context, block: () -> T): T {
        synchronized(this) {
            return try {
                RandomAccessFile(optionsLockFile(context), "rw").use { raf ->
                    raf.channel.lock().use {
                        block()
                    }
                }
            } catch (_: Throwable) {
                block()
            }
        }
    }

    private fun readVpnOptionsUnlocked(ctx: Context): VpnOptions {
        val file = optionsFile(ctx)
        if (!file.exists()) return VpnOptions(nodeName = activeNodeName)
        return try {
            val json = JSONObject(file.readText())
            val list = mutableListOf<String>()
            val array = json.optJSONArray("perAppList")
            if (array != null) {
                for (i in 0 until array.length()) list.add(array.optString(i))
            }
            VpnOptions(
                perAppMode = json.optString("perAppMode", "off"),
                perAppList = list,
                nodeName = json.optString("nodeName", activeNodeName),
                language = json.optString("language", "zh").ifEmpty { "zh" },
                proxyMode = json.optString("proxyMode", "rule").ifEmpty { "rule" },
                notifyShowSpeed = json.optBoolean("notifyShowSpeed", true),
                notifyShowNode = json.optBoolean("notifyShowNode", true),
                clashApiPort = json.optInt("clashApiPort", 9090).let { if (it in 1024..65535) it else 9090 },
                clashApiSecret = json.optString("clashApiSecret", ""),
            )
        } catch (_: Throwable) {
            VpnOptions(nodeName = activeNodeName)
        }
    }

    private fun cacheOptions(options: VpnOptions) {
        cachedProxyMode = options.proxyMode.ifEmpty { "rule" }
        cachedClashApiPort = options.clashApiPort.takeIf { it in 1024..65535 } ?: 9090
    }

    private fun writeVpnOptionsUnlocked(ctx: Context, options: VpnOptions) {
        try {
            val file = optionsFile(ctx)
            val json = JSONObject()
                .put("perAppMode", options.perAppMode)
                .put("perAppList", JSONArray(options.perAppList))
                .put("nodeName", options.nodeName)
                .put("language", options.language)
                .put("proxyMode", options.proxyMode)
                .put("notifyShowSpeed", options.notifyShowSpeed)
                .put("notifyShowNode", options.notifyShowNode)
                .put("clashApiPort", options.clashApiPort)
                .put("clashApiSecret", options.clashApiSecret)
            atomicWrite(file, json.toString())
        } catch (_: Throwable) {
        }
    }

    /// Atomically updates the cross-process options file under a file lock so
    /// concurrent writes from the UI and `:vpn` processes do not clobber fields.
    fun updateVpnOptions(context: Context, transform: (VpnOptions) -> VpnOptions): VpnOptions {
        val next = withOptionsLock(context) {
            val updated = transform(readVpnOptionsUnlocked(context))
            writeVpnOptionsUnlocked(context, updated)
            updated
        }
        cacheOptions(next)
        return next
    }

    /// Single-writer cross-process options file (replaces multi-process
    /// SharedPreferences, whose per-process cache is unreliable across `:vpn`).
    fun saveVpnOptions(
        context: Context,
        perAppMode: String,
        perAppList: List<String>,
        nodeName: String,
        language: String = "zh",
        proxyMode: String = "rule",
        notifyShowSpeed: Boolean = true,
        notifyShowNode: Boolean = true,
        clashApiPort: Int = 9090,
        clashApiSecret: String = "",
    ) {
        val options = VpnOptions(
            perAppMode = perAppMode,
            perAppList = perAppList,
            nodeName = nodeName,
            language = language,
            proxyMode = proxyMode,
            notifyShowSpeed = notifyShowSpeed,
            notifyShowNode = notifyShowNode,
            clashApiPort = clashApiPort,
            clashApiSecret = clashApiSecret,
        )
        withOptionsLock(context) {
            writeVpnOptionsUnlocked(context, options)
        }
        cacheOptions(options)
    }

    fun readVpnOptions(context: Context? = appContext): VpnOptions {
        val ctx = context ?: appContext ?: return VpnOptions()
        val options = withOptionsLock(ctx) {
            readVpnOptionsUnlocked(ctx)
        }
        cacheOptions(options)
        return options
    }
}
