package app.routa.routa

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.IpPrefix
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.system.OsConstants
import android.util.Base64
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.nekohasekai.libbox.AutoRedirectHandlerRef
import io.nekohasekai.libbox.AutoRedirectSession
import io.nekohasekai.libbox.BridgeOptions
import io.nekohasekai.libbox.BridgeSession
import io.nekohasekai.libbox.CommandServer
import io.nekohasekai.libbox.CommandServerHandler
import io.nekohasekai.libbox.ConnectionOwner
import io.nekohasekai.libbox.InterfaceTypeCellular
import io.nekohasekai.libbox.InterfaceTypeEthernet
import io.nekohasekai.libbox.InterfaceTypeOther
import io.nekohasekai.libbox.InterfaceTypeWIFI
import io.nekohasekai.libbox.InterfaceUpdateListenerRef
import io.nekohasekai.libbox.LocalDNSTransport
import io.nekohasekai.libbox.NeighborUpdateListenerRef
import io.nekohasekai.libbox.NetworkInterface as CoreNetworkInterface
import io.nekohasekai.libbox.Notification as CoreNotification
import io.nekohasekai.libbox.OverrideOptions
import io.nekohasekai.libbox.PlatformInterface
import io.nekohasekai.libbox.PlatformUser
import io.nekohasekai.libbox.RoutePrefix
import io.nekohasekai.libbox.SetupOptions
import io.nekohasekai.libbox.ShellSession
import io.nekohasekai.libbox.SystemProxyStatus
import io.nekohasekai.libbox.TunOptions
import io.nekohasekai.libbox.WIFIState
import io.nekohasekai.libbox.newCommandServer
import io.nekohasekai.libbox.checkConfig as libboxCheckConfig
import io.nekohasekai.libbox.setup as libboxSetup
import io.nekohasekai.libbox.version as libboxVersion
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONObject
import java.io.File
import java.net.Inet6Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.InterfaceAddress
import java.net.NetworkInterface
import java.security.KeyStore
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class RoutaVpnService : VpnService(), PlatformInterface, CommandServerHandler {

    companion object {
        private const val TAG = "RoutaVpnService"
        private const val CHANNEL_ID = "routa_vpn_channel"
        private const val NOTIFICATION_ID = 1001

        const val ACTION_START = "app.routa.routa.ACTION_START"
        const val ACTION_STOP = "app.routa.routa.ACTION_STOP"
        const val ACTION_RELOAD = "app.routa.routa.ACTION_RELOAD"
        const val ACTION_UPDATE_NODE = "app.routa.routa.ACTION_UPDATE_NODE"
        const val ACTION_UPDATE_DISPLAY = "app.routa.routa.ACTION_UPDATE_DISPLAY"
        const val ACTION_CYCLE_MODE = "app.routa.routa.ACTION_CYCLE_MODE"
        const val ACTION_CHECK_CONFIG = "app.routa.routa.ACTION_CHECK_CONFIG"
        const val ACTION_CHECK_RESULT = "app.routa.routa.ACTION_CHECK_RESULT"
        const val EXTRA_CONFIG_PATH = "config_path"
        const val EXTRA_NODE_NAME = "node_name"
        const val EXTRA_PER_APP_MODE = "per_app_mode"
        const val EXTRA_PER_APP_LIST = "per_app_list"
        const val EXTRA_REQUEST_ID = "request_id"
        const val EXTRA_CHECK_OK = "check_ok"
        const val EXTRA_CHECK_OUTPUT = "check_output"

        // Android has no iOS-style 50 MB extension cap. Production favours
        // throughput: standard buffers + default Go GC with a 128 MiB OOM
        // budget so high-throughput streaming is not killed prematurely.
        private const val OOM_MEMORY_LIMIT_BYTES = 128L * 1024L * 1024L
        private const val CLOSE_TIMEOUT_MS = 1500L
        private const val MAX_SYSTEM_RESTARTS = 3

        @Volatile
        private var libboxInitialized = false

        @Volatile
        private var cachedSystemCerts: List<String>? = null

        fun ensureLibboxSetup(context: Context) {
            if (libboxInitialized) return
            synchronized(this) {
                if (libboxInitialized) return
                val baseDir = File(context.filesDir, "routa").apply { mkdirs() }
                val workingDir = File(baseDir, "runtime").apply { mkdirs() }
                val tempDir = File(context.cacheDir, "routa").apply { mkdirs() }
                libboxSetup(
                    SetupOptions(
                        basePath = baseDir.absolutePath,
                        workingPath = workingDir.absolutePath,
                        tempPath = tempDir.absolutePath,
                        fixAndroidStack = true,
                        commandServerListenPort = 0,
                        commandServerSecret = "",
                        logMaxLines = 200L,
                        debug = false,
                        crashReportSource = "android",
                        appVersion = "1.0.0",
                        appMarketingVersion = "1.0.0",
                        oomKillerEnabled = true,
                        oomKillerDisabled = false,
                        oomMemoryLimit = OOM_MEMORY_LIMIT_BYTES,
                        powerReportEnabled = false,
                        platformMetadata = "",
                    )
                )
                try {
                    val v = libboxVersion()
                    if (v.isNotBlank()) {
                        RoutaVpnState.updateCoreVersion(context.applicationContext, v)
                    }
                } catch (_: Throwable) {
                }
                libboxInitialized = true
            }
        }
    }

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var connectivity: ConnectivityManager
    private lateinit var networkThread: HandlerThread
    private lateinit var networkHandler: Handler

    @Volatile
    private var commandServer: CommandServer? = null

    @Volatile
    private var startGeneration: Int = 0

    @Volatile
    private var tunFd: ParcelFileDescriptor? = null

    @Volatile
    private var interfaceListener: InterfaceUpdateListenerRef? = null

    @Volatile
    private var lastNetworkHandle: Long? = null

    @Volatile
    private var awaitingNetworkReset: Boolean = false

    @Volatile
    private var lastUnderlyingNetwork: Network? = null

    @Volatile
    private var lastInterfaceName: String? = null

    @Volatile
    private var lastInterfaceIndex: Int = -1

    @Volatile
    private var lastInterfaceExpensive: Boolean = false

    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private val uidPackagesCache = ConcurrentHashMap<Int, List<String>>()
    private val networkRefreshRunnable = Runnable { refreshBestUnderlyingNetwork() }

    @Volatile
    private var isScreenOn: Boolean = true

    @Volatile
    private var foregroundStarted: Boolean = false

    private var screenReceiver: BroadcastReceiver? = null

    @Volatile
    private var trafficGeneration: Int = 0

    @Volatile
    private var trafficSocket: WebSocket? = null

    @Volatile
    private var trafficConnecting: Boolean = false

    private var trafficRetryAttempt: Int = 0
    private var trafficRetryRunnable: Runnable? = null
    private var trafficNotifyRunnable: Runnable? = null
    private var trafficStartRunnable: Runnable? = null
    private var lastTrafficNotifyMs: Long = 0L

    @Volatile
    private var lastTrafficParseMs: Long = 0L
    private var lastNotificationKey: String? = null

    private val openPendingIntent: PendingIntent by lazy {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private val stopPendingIntent: PendingIntent by lazy {
        val stopIntent = Intent(this, RoutaVpnService::class.java).apply {
            action = ACTION_STOP
        }
        PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private val cyclePendingIntent: PendingIntent by lazy {
        val cycleIntent = Intent(this, RoutaVpnService::class.java).apply {
            action = ACTION_CYCLE_MODE
        }
        PendingIntent.getService(
            this,
            2,
            cycleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    @Volatile
    private var hasTrafficSample: Boolean = false

    @Volatile
    private var latestUp: Long = 0L

    @Volatile
    private var latestDown: Long = 0L

    private val httpClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(2, TimeUnit.SECONDS)
            .readTimeout(0, TimeUnit.MILLISECONDS)
            .pingInterval(30, TimeUnit.SECONDS)
            .build()
    }

    override fun onCreate() {
        super.onCreate()
        RoutaVpnState.bindContext(this)
        connectivity = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        networkThread = HandlerThread("routa-vpn-network").apply { start() }
        networkHandler = Handler(networkThread.looper)
        registerScreenReceiver()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Android restarts a sticky service with a null intent after ending
        // the process. Do not blindly restart the core if the :vpn process
        // crashed; that would loop in the background with no user present.
        if (intent == null) return handleSystemRestart()
        if (intent.action == ACTION_START || intent.action == ACTION_STOP) {
            RoutaVpnState.resetRestartGuard(this)
        }
        when (intent.action) {
            ACTION_STOP -> {
                stopVpnInternal()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_NODE -> {
                val nodeName = intent.getStringExtra(EXTRA_NODE_NAME) ?: ""
                RoutaVpnState.activeNodeName = nodeName
                RoutaVpnState.updateVpnOptions(this) { it.copy(nodeName = nodeName) }
                if (RoutaVpnState.status == "connected") {
                    RoutaVpnState.update("connected")
                    mainHandler.post { onConnectedUi() }
                }
                return START_STICKY
            }
            ACTION_CYCLE_MODE -> {
                handleCycleModeSilent()
                return START_STICKY
            }
            ACTION_UPDATE_DISPLAY -> {
                val latest = RoutaVpnState.readVpnOptions(this)
                RoutaVpnState.activeNodeName = latest.nodeName
                mainHandler.post {
                    createNotificationChannel()
                    if (RoutaVpnState.status == "connected") {
                        startTrafficMonitorIfNeeded()
                    } else {
                        stopTrafficMonitor()
                    }
                    refreshNotification()
                }
                return START_STICKY
            }
            ACTION_RELOAD -> {
                val cfgPath = intent.getStringExtra(EXTRA_CONFIG_PATH)
                    ?: RoutaVpnState.lastConfigFile(this).absolutePath
                val opts = RoutaVpnState.readVpnOptions(this)
                val nodeName = intent.getStringExtra(EXTRA_NODE_NAME)
                    ?: opts.nodeName
                val perAppMode = intent.getStringExtra(EXTRA_PER_APP_MODE)
                    ?: opts.perAppMode
                val perAppList = intent.getStringArrayListExtra(EXTRA_PER_APP_LIST)
                    ?: opts.perAppList
                RoutaVpnState.activeNodeName = nodeName
                reloadVpnInternal(cfgPath, nodeName, perAppMode, perAppList)
                return START_STICKY
            }
            ACTION_CHECK_CONFIG -> {
                val cfgPath = intent.getStringExtra(EXTRA_CONFIG_PATH)
                val requestId = intent.getIntExtra(EXTRA_REQUEST_ID, -1)
                val localStartId = startId
                executor.execute {
                    var ok = false
                    var output = ""
                    try {
                        if (cfgPath.isNullOrEmpty()) throw IllegalStateException("Missing config path")
                        ensureLibboxSetup(applicationContext)
                        libboxCheckConfig(File(cfgPath).readText())
                        ok = true
                    } catch (t: Throwable) {
                        output = t.message ?: t.toString()
                    }
                    try {
                        if (!cfgPath.isNullOrEmpty()) File(cfgPath).delete()
                    } catch (_: Throwable) {
                    }
                    val result = Intent(ACTION_CHECK_RESULT).apply {
                        setPackage(packageName)
                        putExtra(EXTRA_REQUEST_ID, requestId)
                        putExtra(EXTRA_CHECK_OK, ok)
                        putExtra(EXTRA_CHECK_OUTPUT, output.take(4000))
                    }
                    sendBroadcast(result)
                    if (commandServer == null && tunFd == null) {
                        mainHandler.post { stopSelf(localStartId) }
                    }
                }
                return START_NOT_STICKY
            }
            ACTION_START, VpnService.SERVICE_INTERFACE -> {
                val cfgPath = intent.getStringExtra(EXTRA_CONFIG_PATH)
                    ?: RoutaVpnState.lastConfigFile(this).absolutePath
                val opts = RoutaVpnState.readVpnOptions(this)
                val nodeName = intent.getStringExtra(EXTRA_NODE_NAME)
                    ?: opts.nodeName
                val perAppMode = intent.getStringExtra(EXTRA_PER_APP_MODE)
                    ?: opts.perAppMode
                val perAppList = intent.getStringArrayListExtra(EXTRA_PER_APP_LIST)
                    ?: opts.perAppList
                RoutaVpnState.activeNodeName = nodeName
                if (!startForegroundSafe()) {
                    return START_NOT_STICKY
                }
                startVpnInternal(cfgPath, nodeName, perAppMode, perAppList)
                return START_STICKY
            }
            else -> return START_NOT_STICKY
        }
    }

    /// Reason Android recorded for this app's last :vpn process exit, if any
    /// (Android 11+). One binder read, never touches a trace.
    private fun lastVpnExitReason(): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return try {
            val am = getSystemService(ActivityManager::class.java) ?: return null
            val vpnProcess = "$packageName:vpn"
            am.getHistoricalProcessExitReasons(packageName, 0, 8)
                .asSequence()
                .filter { it.pid != Process.myPid() && it.processName == vpnProcess }
                .maxByOrNull { it.timestamp }
                ?.reason
        } catch (_: Throwable) {
            null
        }
    }

    /// Android's sticky-service restart after the process died. Resume after
    /// an OS memory kill; stay stopped after a crash so a broken config/native
    /// crash cannot form a background restart loop.
    private fun handleSystemRestart(): Int {
        val status = RoutaVpnState.status
        if (status == "disconnected" || status == "error" || status == "disconnecting") {
            if (status == "disconnecting") RoutaVpnState.update("disconnected")
            stopSelf()
            return START_NOT_STICKY
        }
        val reason = lastVpnExitReason()
        if (reason == ApplicationExitInfo.REASON_CRASH ||
            reason == ApplicationExitInfo.REASON_CRASH_NATIVE
        ) {
            Log.w(TAG, "Not restarting VPN core after :vpn process crash (reason=$reason)")
            val language = RoutaVpnState.readVpnOptions(this).language
            RoutaVpnState.update("error", RoutaStrings.vpnServiceCrashed(language))
            stopSelf()
            return START_NOT_STICKY
        }
        if (reason == null) {
            // Android < 11 has no ApplicationExitInfo: bound repeated sticky
            // restarts ourselves so a crash loop still stops in the background.
            val attempts = RoutaVpnState.registerSystemRestart(this)
            if (attempts > MAX_SYSTEM_RESTARTS) {
                Log.w(TAG, "Not restarting VPN core after $attempts system restarts")
                val language = RoutaVpnState.readVpnOptions(this).language
                RoutaVpnState.update(
                    "error",
                    RoutaStrings.vpnServiceRepeatedRestart(language),
                )
                stopSelf()
                return START_NOT_STICKY
            }
        }
        val cfgPath = RoutaVpnState.lastConfigFile(this).absolutePath
        val opts = RoutaVpnState.readVpnOptions(this)
        RoutaVpnState.activeNodeName = opts.nodeName
        if (!startForegroundSafe()) return START_NOT_STICKY
        startVpnInternal(cfgPath, opts.nodeName, opts.perAppMode, opts.perAppList)
        return START_STICKY
    }

    override fun onRevoke() {
        Log.i(TAG, "VPN permission revoked by system")
        stopVpnInternal()
        super.onRevoke()
    }

    override fun onDestroy() {
        // Persist final state synchronously before tearing down the executor;
        // otherwise a stale "connected/disconnecting" snapshot can survive a
        // process/service kill and make the UI think the tunnel is still up.
        if (RoutaVpnState.status != "disconnected" && RoutaVpnState.status != "error") {
            RoutaVpnState.update("disconnected")
        }
        unregisterScreenReceiver()
        stopTrafficMonitor()
        try {
            closeServerAndTun()
        } catch (_: Throwable) {
        }
        networkHandler.removeCallbacksAndMessages(null)
        networkThread.quitSafely()
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun isLoopbackPortFree(port: Int): Boolean {
        if (port !in 1024..65535) return false
        return try {
            ServerSocket().use { socket ->
                socket.reuseAddress = true
                socket.bind(InetSocketAddress(InetAddress.getByName("127.0.0.1"), port))
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun pickLoopbackPort(preferred: Int): Int {
        if (isLoopbackPortFree(preferred)) return preferred
        return try {
            ServerSocket().use { socket ->
                socket.reuseAddress = true
                socket.bind(InetSocketAddress(InetAddress.getByName("127.0.0.1"), 0))
                socket.localPort
            }
        } catch (_: Throwable) {
            preferred
        }
    }

    /// Native starts (QS tile, sticky restart) do not run Dart's port picker.
    /// Check the compiled controller port here, move it to a free loopback
    /// port when taken and persist the actual port for the UI and notifications.
    private fun ensureAvailableClashApiPort(configFile: File, configJson: String): String {
        try {
            val root = JSONObject(configJson)
            val experimental = root.optJSONObject("experimental") ?: return configJson
            val clashApi = experimental.optJSONObject("clash_api") ?: return configJson
            val controller = clashApi.optString("external_controller", "")
            if (controller.isEmpty()) return configJson
            val colon = controller.lastIndexOf(':')
            val current = if (colon >= 0) controller.substring(colon + 1).toIntOrNull() else null
            if (current != null && isLoopbackPortFree(current)) return configJson
            val port = pickLoopbackPort(if (current != null && current in 1024..65535) current else 9090)
            clashApi.put("external_controller", "127.0.0.1:$port")
            experimental.put("clash_api", clashApi)
            root.put("experimental", experimental)
            val patched = root.toString()
            configFile.writeText(patched)
            RoutaVpnState.updateVpnOptions(this) { it.copy(clashApiPort = port) }
            Log.w(TAG, "Clash API port ${current ?: -1} unavailable; using $port")
            return patched
        } catch (_: Throwable) {
            return configJson
        }
    }

    private fun reloadVpnInternal(configPath: String, nodeName: String, perAppMode: String, perAppList: List<String>) {
        val existingServer = commandServer
        if (existingServer == null) {
            if (!startForegroundSafe()) return
            startVpnInternal(configPath, nodeName, perAppMode, perAppList)
            return
        }
        executor.execute {
            try {
                val file = File(configPath)
                if (!file.exists()) {
                    throw IllegalStateException("Config file not found: $configPath")
                }
                val configJson = file.readText()
                val opts = RoutaVpnState.readVpnOptions(this)
                saveRuleRouteSnapshotIfNeeded(opts.proxyMode, configJson)

                val (includePkgs, excludePkgs) = resolvePerAppPackages(perAppMode, perAppList)

                existingServer.startOrReloadService(
                    configJson,
                    OverrideOptions(
                        autoRedirect = false,
                        includePackage = includePkgs,
                        excludePackage = excludePkgs,
                    ),
                )
                RoutaVpnState.update("connected")
                mainHandler.post { onConnectedUi() }
            } catch (t: Throwable) {
                Log.w(TAG, "Hot reload failed; falling back to full restart", t)
                closeServerAndTun()
                // Fall back to a clean start instead of silently dropping the tunnel.
                startVpnInternal(configPath, nodeName, perAppMode, perAppList)
            }
        }
    }

    /// Computes libbox include/exclude package overrides. Rejects allow-list
    /// mode with no selected apps because an empty include list would otherwise
    /// be interpreted by libbox as "route every app".
    private fun resolvePerAppPackages(perAppMode: String, perAppList: List<String>): Pair<List<String>, List<String>> {
        val selfPkg = packageName
        val cleaned = perAppList.map { it.trim() }.filter { it.isNotEmpty() && it != selfPkg }.distinct()
        val includePkgs = if (perAppMode == "include") cleaned else emptyList()
        if (perAppMode == "include" && includePkgs.isEmpty()) {
            throw IllegalStateException("Per-app proxy allow-list mode has no selected applications")
        }
        val excludePkgs = if (perAppMode == "exclude") {
            (cleaned + selfPkg).distinct()
        } else if (perAppMode == "include") {
            emptyList()
        } else {
            listOf(selfPkg)
        }
        return Pair(includePkgs, excludePkgs)
    }

    private fun saveRuleRouteSnapshotIfNeeded(proxyMode: String, configJson: String) {
        if (proxyMode != "rule") return
        try {
            val root = JSONObject(configJson)
            val route = root.optJSONObject("route") ?: return
            val dns = root.optJSONObject("dns")
            val snap = JSONObject()
                .put("route", route)
                .put("dnsFinal", dns?.optString("final", "dns-remote") ?: "dns-remote")
            RoutaVpnState.ruleRouteSnapshotFile(this).writeText(snap.toString())
        } catch (_: Throwable) {
        }
    }

    private fun buildMinimalRules(route: JSONObject): org.json.JSONArray {
        val rules = route.optJSONArray("rules")
        val minimal = org.json.JSONArray()
        if (rules != null) {
            for (i in 0 until rules.length()) {
                val r = rules.optJSONObject(i) ?: continue
                val action = r.optString("action")
                val outbound = r.optString("outbound")
                if (action == "sniff" || action == "hijack-dns" || outbound == "tailscale") {
                    minimal.put(r)
                }
            }
        }
        return minimal
    }

    private fun handleCycleModeSilent() {
        val current = RoutaVpnState.readVpnOptions(this)
        val nextMode = when (current.proxyMode) {
            "rule" -> "global"
            "global" -> "direct"
            else -> "rule"
        }

        // Only persist `proxyMode` in `:vpn` when we can actually patch the
        // running config. If returning to `rule` without a saved snapshot, ask
        // the UI to recompile; if the UI process was killed by power saver,
        // notification and core stay consistent on the current mode.
        val snapMissing =
            nextMode == "rule" && !RoutaVpnState.ruleRouteSnapshotFile(this).exists()
        if (!snapMissing) {
            RoutaVpnState.updateVpnOptions(this) { it.copy(proxyMode = nextMode) }
            mainHandler.post { refreshNotification() }
        }

        val intent = Intent(RoutaVpnState.ACTION_MODE_CHANGED).apply {
            setPackage(packageName)
            putExtra(RoutaVpnState.EXTRA_PROXY_MODE, nextMode)
            putExtra(RoutaVpnState.EXTRA_NEEDS_RELOAD, snapMissing)
        }
        sendBroadcast(intent)

        if (!snapMissing && RoutaVpnState.status == "connected" && commandServer != null) {
            executor.execute {
                applySilentModePatch(nextMode, current.perAppMode, current.perAppList)
            }
        }
    }

    private fun applySilentModePatch(nextMode: String, perAppMode: String, perAppList: List<String>) {
        try {
            val cfgFile = RoutaVpnState.lastConfigFile(this)
            if (!cfgFile.exists()) return
            val root = JSONObject(cfgFile.readText())
            val route = root.optJSONObject("route") ?: return
            val dns = root.optJSONObject("dns")
            when (nextMode) {
                "rule" -> {
                    val snapFile = RoutaVpnState.ruleRouteSnapshotFile(this)
                    if (snapFile.exists()) {
                        val snap = JSONObject(snapFile.readText())
                        val savedRoute = snap.optJSONObject("route")
                        if (savedRoute != null) {
                            root.put("route", savedRoute)
                        }
                        dns?.put("final", snap.optString("dnsFinal", "dns-remote"))
                    }
                }
                "global" -> {
                    route.put("rules", buildMinimalRules(route))
                    route.put("final", "proxy")
                    dns?.put("final", "dns-remote")
                }
                "direct" -> {
                    route.put("rules", buildMinimalRules(route))
                    route.put("final", "direct")
                    dns?.put("final", "dns-direct")
                }
            }
            val patched = root.toString()
            cfgFile.writeText(patched)
            val (includePkgs, excludePkgs) = resolvePerAppPackages(perAppMode, perAppList)
            commandServer?.startOrReloadService(
                patched,
                OverrideOptions(
                    autoRedirect = false,
                    includePackage = includePkgs,
                    excludePackage = excludePkgs,
                ),
            )
        } catch (t: Throwable) {
            Log.w(TAG, "Silent mode patch failed for $nextMode", t)
        }
    }

    private fun startVpnInternal(configPath: String, nodeName: String, perAppMode: String, perAppList: List<String>) {
        val gen = ++startGeneration
        RoutaVpnState.update("connecting")
        mainHandler.post { refreshNotification() }
        executor.execute {
            if (gen != startGeneration) return@execute
            try {
                ensureLibboxSetup(applicationContext)
                if (gen != startGeneration) return@execute
                val file = File(configPath)
                if (!file.exists()) {
                    throw IllegalStateException("Config file not found: $configPath")
                }
                val configJson = file.readText()
                val effectiveConfig = ensureAvailableClashApiPort(file, configJson)
                val opts = RoutaVpnState.readVpnOptions(this)
                saveRuleRouteSnapshotIfNeeded(opts.proxyMode, effectiveConfig)

                val (includePkgs, excludePkgs) = resolvePerAppPackages(perAppMode, perAppList)

                // Tear down any previous instance cleanly.
                closeServerAndTun()
                if (gen != startGeneration) return@execute

                val server = newCommandServer(this, this) ?: error("Failed to create CommandServer")
                commandServer = server
                server.start()
                if (gen != startGeneration) {
                    closeServerAndTun()
                    return@execute
                }
                server.startOrReloadService(
                    effectiveConfig,
                    OverrideOptions(
                        autoRedirect = false,
                        includePackage = includePkgs,
                        excludePackage = excludePkgs,
                    ),
                )
                if (gen != startGeneration) {
                    closeServerAndTun()
                    return@execute
                }

                RoutaVpnState.update("connected")
                RoutaVpnState.resetRestartGuard(this)
                mainHandler.post { onConnectedUi() }
            } catch (t: Throwable) {
                if (gen != startGeneration) {
                    closeServerAndTun()
                    return@execute
                }
                Log.e(TAG, "Failed to start VPN", t)
                closeServerAndTun()
                val msg = t.message ?: t.toString()
                RoutaVpnState.update("error", msg)
                mainHandler.post {
                    stopForegroundCompat()
                    stopSelf()
                }
            }
        }
    }

    private fun stopVpnInternal(stopSelfAfter: Boolean = true) {
        startGeneration++
        if (RoutaVpnState.status == "disconnected" && commandServer == null && tunFd == null) {
            if (stopSelfAfter) {
                stopForegroundCompat()
                stopSelf()
            }
            return
        }
        RoutaVpnState.update("disconnecting")
        stopTrafficMonitor()
        executor.execute {
            closeServerAndTun()
            RoutaVpnState.update("disconnected")
            if (stopSelfAfter) {
                mainHandler.post {
                    stopForegroundCompat()
                    stopSelf()
                }
            }
        }
    }

    private fun closeServerAndTun() {
        stopTrafficMonitor()
        unregisterNetworkMonitor()
        try {
            setUnderlyingNetworks(null)
        } catch (_: Throwable) {
        }
        lastUnderlyingNetwork = null
        awaitingNetworkReset = false
        val server = commandServer
        commandServer = null
        val fd = tunFd
        tunFd = null
        try {
            fd?.close()
        } catch (_: Throwable) {
        }
        if (server == null) return
        // Core teardown runs off the caller (possibly the main thread) with a
        // bounded wait so a stalled native close cannot queue up stop/start
        // commands forever or trigger an ANR.
        val closer = Thread({
            try {
                server.closeService()
            } catch (t: Throwable) {
                Log.w(TAG, "closeService error", t)
            }
            try {
                server.close()
            } catch (t: Throwable) {
                Log.w(TAG, "commandServer.close error", t)
            }
        }, "routa-vpn-close")
        closer.isDaemon = true
        closer.start()
        try {
            closer.join(CLOSE_TIMEOUT_MS)
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
        }
        if (closer.isAlive) {
            Log.w(TAG, "Core close timed out after ${CLOSE_TIMEOUT_MS}ms")
        }
    }

    // -------------------------------------------------------------------------
    // CommandServerHandler
    // -------------------------------------------------------------------------

    override fun serviceStop() {
        stopVpnInternal()
    }

    override fun serviceReload() {
        val cfgFile = RoutaVpnState.lastConfigFile(this)
        if (cfgFile.exists()) {
            val opts = RoutaVpnState.readVpnOptions(this)
            startVpnInternal(cfgFile.absolutePath, opts.nodeName, opts.perAppMode, opts.perAppList)
        }
    }

    override fun getSystemProxyStatus(): SystemProxyStatus = SystemProxyStatus(false, false)

    override fun setSystemProxyEnabled(enabled: Boolean) {}

    override fun triggerNativeCrash() {
        throw RuntimeException("Triggered native crash test")
    }

    override fun writeDebugMessage(message: String) {
        Log.d(TAG, message)
    }

    override fun connectSSHAgent(): Int = -1

    // -------------------------------------------------------------------------
    // PlatformInterface
    // -------------------------------------------------------------------------

    override fun usePlatformAutoDetectInterfaceControl(): Boolean = true

    override fun autoDetectInterfaceControl(fd: Int) {
        if (!protect(fd)) {
            Log.e(TAG, "VpnService.protect failed for fd=$fd; traffic may loop back into VPN")
        }
    }

    override fun openTun(options: TunOptions): Int {
        if (prepare(this) != null) {
            error("VPN permission is missing")
        }

        val builder = Builder()
            .setSession("Routa")
            .setMtu(if (options.mtu > 0) options.mtu else 1500)

        // strict_route=false mirrors sing-box: allow apps to bypass the VPN.
        if (!options.strictRoute) {
            builder.allowBypass()
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val underlying = pickBestUnderlyingNetwork()
            val metered = underlying != null &&
                !(connectivity.getNetworkCapabilities(underlying)
                    ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) ?: true)
            builder.setMetered(metered)
        }

        for (addr in options.inet4Address) {
            builder.addAddress(addr.address, addr.prefix)
        }
        for (addr in options.inet6Address) {
            builder.addAddress(addr.address, addr.prefix)
        }

        if (options.autoRoute) {
            options.dnsServerAddress.forEach { dns ->
                try {
                    builder.addDnsServer(dns)
                } catch (t: Throwable) {
                    Log.w(TAG, "Failed to add DNS server $dns", t)
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                if (options.inet4RouteAddress.isNotEmpty()) {
                    options.inet4RouteAddress.forEach { builder.addRoute(it.toIpPrefix()) }
                } else {
                    builder.addRoute("0.0.0.0", 0)
                }
                if (options.inet6RouteAddress.isNotEmpty()) {
                    options.inet6RouteAddress.forEach { builder.addRoute(it.toIpPrefix()) }
                } else {
                    // Always capture IPv6 into the tunnel even when IPv6 is
                    // disabled, otherwise IPv6 DNS/data silently bypasses VPN.
                    try {
                        builder.addRoute("::", 0)
                    } catch (t: Throwable) {
                        Log.w(TAG, "Failed to add IPv6 route", t)
                    }
                }
                options.inet4RouteExcludeAddress.forEach { builder.excludeRoute(it.toIpPrefix()) }
                options.inet6RouteExcludeAddress.forEach { builder.excludeRoute(it.toIpPrefix()) }
            } else {
                if (options.inet4RouteRange.isNotEmpty()) {
                    options.inet4RouteRange.forEach { builder.addRoute(it.address, it.prefix) }
                } else {
                    builder.addRoute("0.0.0.0", 0)
                }
                if (options.inet6RouteRange.isNotEmpty()) {
                    options.inet6RouteRange.forEach { builder.addRoute(it.address, it.prefix) }
                } else {
                    try {
                        builder.addRoute("::", 0)
                    } catch (t: Throwable) {
                        Log.w(TAG, "Failed to add IPv6 route", t)
                    }
                }
            }

            if (options.includePackage.isNotEmpty()) {
                options.includePackage.forEach { pkg ->
                    if (pkg != packageName) {
                        try {
                            builder.addAllowedApplication(pkg)
                        } catch (_: PackageManager.NameNotFoundException) {
                        }
                    }
                }
            } else {
                val excludes = (options.excludePackage + packageName).distinct()
                excludes.forEach { pkg ->
                    try {
                        builder.addDisallowedApplication(pkg)
                    } catch (_: PackageManager.NameNotFoundException) {
                    }
                }
            }
        }

        val pfd = builder.establish() ?: error("Failed to establish VPN interface")
        tunFd?.close()
        tunFd = pfd
        try {
            val initial = pickBestUnderlyingNetwork()
            if (initial != null) {
                lastUnderlyingNetwork = initial
                setUnderlyingNetworks(arrayOf(initial))
            }
        } catch (t: Throwable) {
            Log.w(TAG, "Failed to set initial underlying network", t)
        }
        return pfd.fd
    }

    override fun findConnectionOwner(
        ipProtocol: Int,
        sourceAddress: String,
        sourcePort: Int,
        destinationAddress: String,
        destinationPort: Int,
    ): ConnectionOwner {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return ConnectionOwner(-1, "", "", emptyList(), emptyList())
        }
        val uid = connectivity.getConnectionOwnerUid(
            ipProtocol,
            InetSocketAddress(sourceAddress, sourcePort),
            InetSocketAddress(destinationAddress, destinationPort),
        )
        val packages = if (uid != Process.INVALID_UID) {
            uidPackagesCache[uid] ?: packageManager.getPackagesForUid(uid)?.toList().orEmpty().also {
                if (it.isNotEmpty() && uidPackagesCache.size < 512) uidPackagesCache[uid] = it
            }
        } else {
            emptyList()
        }
        return ConnectionOwner(
            userId = uid,
            userName = packages.firstOrNull() ?: "",
            processPath = "",
            processPaths = emptyList(),
            androidPackageNames = packages,
        )
    }

    override fun startDefaultInterfaceMonitor(listener: InterfaceUpdateListenerRef?) {
        unregisterNetworkMonitor()
        interfaceListener = listener
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            .build()
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                scheduleNetworkRefresh(60L)
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                // Capability updates fire often (RSSI/validated/metered changes);
                // coalesce them so we do not rescan all networks on every callback.
                scheduleNetworkRefresh(250L)
            }

            override fun onLost(network: Network) {
                scheduleNetworkRefresh(60L)
            }
        }
        networkCallback = cb
        try {
            connectivity.registerNetworkCallback(request, cb)
            scheduleNetworkRefresh(0L)
        } catch (t: Throwable) {
            networkCallback = null
            Log.w(TAG, "registerNetworkCallback failed", t)
        }
    }

    private fun scheduleNetworkRefresh(delayMs: Long) {
        if (networkCallback == null) return
        networkHandler.removeCallbacks(networkRefreshRunnable)
        networkHandler.postDelayed(networkRefreshRunnable, delayMs)
    }

    private fun networkPriority(caps: NetworkCapabilities): Int {
        var score = 0
        if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) score += 100
        score += when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> 30
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> 20
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> 10
            else -> 1
        }
        return score
    }

    private fun pickBestUnderlyingNetwork(): Network? {
        var best: Network? = null
        var bestScore = -1
        for (network in connectivity.allNetworks) {
            val caps = connectivity.getNetworkCapabilities(network) ?: continue
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) continue
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)) continue
            val score = networkPriority(caps)
            if (score > bestScore) {
                bestScore = score
                best = network
            }
        }
        return best
    }

    private fun refreshBestUnderlyingNetwork() {
        val network = pickBestUnderlyingNetwork()
        updateUnderlyingNetworks(network)
        val listener = interfaceListener ?: return
        if (network == null) {
            val hadInterface = lastInterfaceName != null || lastNetworkHandle != null
            if (hadInterface) {
                lastInterfaceName = null
                lastInterfaceIndex = -1
                lastInterfaceExpensive = false
                lastNetworkHandle = null
                awaitingNetworkReset = true
                try {
                    listener.updateDefaultInterface("", -1, false, false)
                } catch (_: Throwable) {
                }
            }
            return
        }
        notifyDefaultInterface(network)
    }

    private fun updateUnderlyingNetworks(network: Network?) {
        if (network === lastUnderlyingNetwork) return
        lastUnderlyingNetwork = network
        try {
            if (network == null) {
                setUnderlyingNetworks(null)
            } else {
                setUnderlyingNetworks(arrayOf(network))
            }
        } catch (t: Throwable) {
            Log.w(TAG, "setUnderlyingNetworks failed", t)
        }
    }

    private fun notifyDefaultInterface(network: Network) {
        val listener = interfaceListener ?: return
        try {
            // A newly available network may not have its interface name/index
            // populated yet. Wait briefly on this dedicated network thread
            // (never the main thread: updateDefaultInterface calls into the
            // core and can block while it rescans interfaces).
            var lp: LinkProperties? = null
            var caps: NetworkCapabilities? = null
            var ifName: String? = null
            var ifIndex = -1
            for (attempt in 0 until 10) {
                lp = connectivity.getLinkProperties(network)
                caps = connectivity.getNetworkCapabilities(network)
                ifName = lp?.interfaceName
                ifIndex = ifName?.let { NetworkInterface.getByName(it)?.index } ?: -1
                if (lp != null && caps != null && ifName != null && ifIndex >= 0) break
                if (attempt < 9) {
                    try {
                        Thread.sleep(100L)
                    } catch (_: InterruptedException) {
                        Thread.currentThread().interrupt()
                        return
                    }
                }
            }
            val link = lp ?: return
            val capabilities = caps ?: return
            val name = ifName ?: return
            if (ifIndex < 0) return
            val index = if (name == lastInterfaceName && lastInterfaceIndex >= 0) {
                lastInterfaceIndex
            } else {
                ifIndex
            }
            val isExpensive = !capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            val displayName = name

            val handle = network.networkHandle
            val previousHandle = lastNetworkHandle
            val interfaceChanged =
                lastInterfaceName != displayName ||
                    lastInterfaceIndex != index ||
                    lastInterfaceExpensive != isExpensive

            if (interfaceChanged) {
                lastInterfaceName = displayName
                lastInterfaceIndex = index
                lastInterfaceExpensive = isExpensive
                listener.updateDefaultInterface(displayName, index, isExpensive, false)
            }

            // Reset stalled sockets when switching between distinct real networks
            // (e.g. Wi-Fi <-> Cellular) or after a full network loss (airplane mode,
            // Wi-Fi off) and recovery, ignoring RSSI/capability updates on the same link.
            lastNetworkHandle = handle
            val needsReset =
                (previousHandle != null && previousHandle != handle) ||
                    awaitingNetworkReset
            awaitingNetworkReset = false
            if (needsReset) {
                executor.execute {
                    try {
                        commandServer?.resetNetwork()
                    } catch (_: Throwable) {
                    }
                    try {
                        sendBroadcast(
                            Intent(RoutaVpnState.ACTION_NETWORK_CHANGED)
                                .setPackage(packageName),
                        )
                    } catch (_: Throwable) {
                    }
                }
            }
        } catch (t: Throwable) {
            Log.w(TAG, "notifyDefaultInterface failed", t)
        }
    }

    private fun unregisterNetworkMonitor() {
        lastNetworkHandle = null
        lastInterfaceName = null
        lastInterfaceIndex = -1
        lastInterfaceExpensive = false
        awaitingNetworkReset = false
        lastUnderlyingNetwork = null
        networkHandler.removeCallbacks(networkRefreshRunnable)
        val cb = networkCallback
        networkCallback = null
        if (cb != null) {
            try {
                connectivity.unregisterNetworkCallback(cb)
            } catch (_: Throwable) {
            }
        }
        try {
            interfaceListener?.close()
        } catch (_: Throwable) {
        }
        interfaceListener = null
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListenerRef?) {
        unregisterNetworkMonitor()
    }

    override fun getInterfaces(): List<CoreNetworkInterface> {
        val result = mutableListOf<CoreNetworkInterface>()
        val allIfaces = try {
            NetworkInterface.getNetworkInterfaces()?.toList().orEmpty()
        } catch (_: Throwable) {
            emptyList()
        }
        for (network in connectivity.allNetworks) {
            val lp = connectivity.getLinkProperties(network) ?: continue
            val caps = connectivity.getNetworkCapabilities(network) ?: continue
            val name = lp.interfaceName ?: continue
            val nif = allIfaces.find { it.name == name } ?: continue
            val type = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> InterfaceTypeWIFI
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> InterfaceTypeCellular
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> InterfaceTypeEthernet
                else -> InterfaceTypeOther
            }
            val mtu = runCatching { nif.mtu }.getOrDefault(0)
            var flags = 0
            if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                flags = flags or OsConstants.IFF_UP or OsConstants.IFF_RUNNING
            }
            if (nif.isLoopback) flags = flags or OsConstants.IFF_LOOPBACK
            if (nif.isPointToPoint) flags = flags or OsConstants.IFF_POINTOPOINT
            if (nif.supportsMulticast()) flags = flags or OsConstants.IFF_MULTICAST
            result.add(
                CoreNetworkInterface(
                    index = nif.index,
                    mtu = mtu,
                    name = name,
                    addresses = nif.interfaceAddresses.map { it.toCidr() },
                    flags = flags,
                    type = type,
                    dnsServer = lp.dnsServers.mapNotNull { it.hostAddress },
                    dnsSearchDomain = emptyList(),
                    gateway = emptyList(),
                    metered = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED),
                )
            )
        }
        return result
    }

    override fun localDNSTransport(): LocalDNSTransport? = null

    override fun systemCertificates(): List<String> {
        cachedSystemCerts?.let { return it }
        val certs = mutableListOf<String>()
        try {
            val ks = KeyStore.getInstance("AndroidCAStore")
            ks.load(null, null)
            val aliases = ks.aliases()
            while (aliases.hasMoreElements()) {
                val cert = ks.getCertificate(aliases.nextElement()) ?: continue
                val b64 = Base64.encodeToString(cert.encoded, Base64.NO_WRAP)
                certs.add("-----BEGIN CERTIFICATE-----\n$b64\n-----END CERTIFICATE-----")
            }
            if (certs.isNotEmpty()) {
                cachedSystemCerts = certs
            }
        } catch (t: Throwable) {
            Log.w(TAG, "systemCertificates failed", t)
        }
        return certs
    }

    override fun clearDNSCache() {}

    override fun readWIFIState(): WIFIState = WIFIState("", "")

    override fun underNetworkExtension(): Boolean = false

    override fun underAppStore(): Boolean = false

    override fun includeAllNetworks(): Boolean = false

    override fun registerMyInterface(name: String) {}

    override fun sendNotification(notification: CoreNotification) {
        mainHandler.post { refreshNotification() }
    }

    override fun cancelNotification(identifier: String, typeID: Int) {}

    override fun startNeighborMonitor(listener: NeighborUpdateListenerRef?) {
        try {
            listener?.close()
        } catch (_: Throwable) {
        }
    }

    override fun closeNeighborMonitor(listener: NeighborUpdateListenerRef?) {
        try {
            listener?.close()
        } catch (_: Throwable) {
        }
    }

    override fun usePlatformShell(): Boolean = false

    override fun checkPlatformShell() {
        error("Platform shell not supported")
    }

    override fun openShellSession(
        user: PlatformUser,
        command: String,
        environ: List<String>,
        term: String,
        rows: Int,
        cols: Int,
    ): ShellSession {
        error("Platform shell not supported")
    }

    override fun lookupUser(username: String): PlatformUser {
        error("Platform user lookup not supported")
    }

    override fun lookupSFTPServer(): String {
        error("SFTP server not supported")
    }

    override fun readSystemSSHHostKey(): String {
        error("SSH host key not supported")
    }

    override fun tailscaleHostname(): String = "${Build.MANUFACTURER} ${Build.MODEL}"

    override fun usePlatformBridge(): Boolean = false

    override fun createBridge(options: BridgeOptions): BridgeSession {
        error("Platform bridge not supported")
    }

    override fun usePlatformAutoRedirect(): Boolean = false

    override fun createAutoRedirect(
        options: ByteArray,
        handler: AutoRedirectHandlerRef?,
    ): AutoRedirectSession? {
        try {
            handler?.close()
        } catch (_: Throwable) {
        }
        error("Platform auto redirect not supported")
    }

    // -------------------------------------------------------------------------
    // Notification helpers
    // -------------------------------------------------------------------------

    private fun options(): VpnOptions = RoutaVpnState.readVpnOptions(this)

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val language = options().language
            val channel = NotificationChannel(
                CHANNEL_ID,
                RoutaStrings.channelName(language),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = RoutaStrings.channelDescription(language)
                setShowBadge(false)
                enableVibration(false)
                setSound(null, null)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun formatRateValue(bytesPerSecond: Long): String {
        val value = bytesPerSecond.coerceAtLeast(0L).toDouble()
        if (value < 1024.0) return "${value.toLong()} B/s"
        val units = arrayOf("KB/s", "MB/s", "GB/s", "TB/s")
        var scaled = value / 1024.0
        var unit = 0
        while (scaled >= 1024.0 && unit < units.size - 1) {
            scaled /= 1024.0
            unit++
        }
        val text = if (scaled >= 100.0) {
            String.format(Locale.US, "%.0f", scaled)
        } else {
            String.format(Locale.US, "%.1f", scaled)
        }
        return "$text ${units[unit]}"
    }

    private fun formatRate(down: Long, up: Long): String =
        "↓ ${formatRateValue(down)}  ↑ ${formatRateValue(up)}"

    private fun buildNotification(): Notification {
        val opts = options()
        val language = opts.language
        val status = RoutaVpnState.status
        val connected = status == "connected"
        val node = opts.nodeName.trim()
        val showNode = opts.notifyShowNode && node.isNotEmpty()
        val showSpeed = connected && opts.notifyShowSpeed && isScreenOn && hasTrafficSample
        val modeLabel = RoutaStrings.mode(language, opts.proxyMode)
        val stateLabel = when (status) {
            "connected" -> RoutaStrings.stateConnected(language)
            "disconnecting" -> RoutaStrings.stateDisconnecting(language)
            else -> RoutaStrings.stateConnecting(language)
        }
        val contentParts = mutableListOf<String>()
        if (showNode) contentParts.add(node)
        if (showSpeed) contentParts.add(formatRate(latestDown, latestUp))
        if (contentParts.isEmpty()) contentParts.add(if (connected) modeLabel else stateLabel)
        val content = contentParts.joinToString(" · ")

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_routa)
            .setContentTitle("Routa · $stateLabel")
            .setContentText(content)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(openPendingIntent)
            .addAction(0, RoutaStrings.actionCycleMode(language), cyclePendingIntent)
            .addAction(0, RoutaStrings.actionDisconnect(language), stopPendingIntent)
        if (connected) {
            if (content != modeLabel) builder.setSubText(modeLabel)
            val since = RoutaVpnState.connectedAtEpochMs
            if (since != null) {
                builder.setWhen(since).setShowWhen(true).setUsesChronometer(true)
            } else {
                builder.setShowWhen(false)
            }
            if (content != modeLabel) {
                builder.setStyle(NotificationCompat.BigTextStyle().bigText("$content\n$modeLabel"))
            } else {
                builder.setStyle(NotificationCompat.BigTextStyle().bigText(content))
            }
        } else {
            builder.setShowWhen(false)
        }
        return builder.build()
    }

    private fun startForegroundSafe(): Boolean {
        return try {
            startForegroundCompat()
            true
        } catch (t: Throwable) {
            Log.e(TAG, "Unable to enter foreground service", t)
            RoutaVpnState.update("error", t.message ?: t.toString())
            stopSelf()
            false
        }
    }

    private fun startForegroundCompat() {
        foregroundStarted = true
        lastNotificationKey = null
        val notification = buildNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (t: Throwable) {
            foregroundStarted = false
            throw t
        }
    }

    private fun refreshNotification() {
        if (!foregroundStarted) return
        val opts = options()
        val status = RoutaVpnState.status
        val connected = status == "connected"
        val showSpeed = connected && opts.notifyShowSpeed && isScreenOn && hasTrafficSample
        val key = buildString {
            append(status).append('|')
            append(opts.language).append('|')
            append(opts.proxyMode).append('|')
            append(opts.nodeName.trim()).append('|')
            append(opts.notifyShowNode).append('|')
            append(showSpeed).append('|')
            if (showSpeed) append(formatRate(latestDown, latestUp))
            append('|').append(RoutaVpnState.connectedAtEpochMs ?: 0L)
        }
        if (key == lastNotificationKey) return
        lastNotificationKey = key
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: Throwable) {
        }
    }

    private fun stopForegroundCompat() {
        foregroundStarted = false
        lastNotificationKey = null
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Throwable) {
        }
    }

    // -------------------------------------------------------------------------
    // Live speed monitor for the notification (screen-on only)
    // -------------------------------------------------------------------------

    private fun registerScreenReceiver() {
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        isScreenOn = pm?.isInteractive ?: true
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val nowOn = when (intent?.action) {
                    Intent.ACTION_SCREEN_ON -> true
                    Intent.ACTION_SCREEN_OFF -> false
                    else -> isScreenOn
                }
                if (nowOn == isScreenOn) return
                isScreenOn = nowOn
                if (nowOn) {
                    startTrafficMonitorIfNeeded()
                    refreshNotification()
                } else {
                    stopTrafficMonitor(refresh = true)
                }
            }
        }
        screenReceiver = receiver
        try {
            ContextCompat.registerReceiver(this, receiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
        } catch (_: Throwable) {
        }
    }

    private fun unregisterScreenReceiver() {
        val receiver = screenReceiver ?: return
        screenReceiver = null
        try {
            unregisterReceiver(receiver)
        } catch (_: Throwable) {
        }
    }

    private fun startTrafficMonitorIfNeeded() {
        val opts = options()
        val shouldRun = foregroundStarted &&
            RoutaVpnState.status == "connected" &&
            opts.notifyShowSpeed &&
            isScreenOn
        if (!shouldRun) {
            stopTrafficMonitor()
            return
        }
        if (trafficSocket != null || trafficConnecting) return
        trafficRetryRunnable?.let { mainHandler.removeCallbacks(it) }
        trafficRetryRunnable = null
        val gen = ++trafficGeneration
        trafficConnecting = true
        val request = try {
            val builder = Request.Builder().url("ws://127.0.0.1:${opts.clashApiPort}/traffic")
            if (opts.clashApiSecret.isNotEmpty()) {
                builder.addHeader("Authorization", "Bearer ${opts.clashApiSecret}")
            }
            builder.build()
        } catch (_: Throwable) {
            trafficConnecting = false
            return
        }
        try {
            httpClient.newWebSocket(request, object : WebSocketListener() {
                override fun onOpen(webSocket: WebSocket, response: Response) {
                    mainHandler.post {
                        if (gen != trafficGeneration) {
                            try {
                                webSocket.close(1000, null)
                            } catch (_: Throwable) {
                            }
                            return@post
                        }
                        trafficConnecting = false
                        trafficSocket = webSocket
                        trafficRetryAttempt = 0
                    }
                }

                override fun onMessage(webSocket: WebSocket, text: String) {
                    val now = SystemClock.elapsedRealtime()
                    // Skip intermediate frames inside the 3s notification window
                    // before allocating JSONObject or posting to the main thread.
                    if (lastTrafficParseMs > 0L && now - lastTrafficParseMs < 2500L) return
                    lastTrafficParseMs = now
                    try {
                        val json = JSONObject(text)
                        val up = json.optLong("up", 0L).coerceAtLeast(0L)
                        val down = json.optLong("down", 0L).coerceAtLeast(0L)
                        mainHandler.post {
                            if (gen != trafficGeneration) return@post
                            latestUp = up
                            latestDown = down
                            hasTrafficSample = true
                            scheduleTrafficNotification()
                        }
                    } catch (_: Throwable) {
                    }
                }

                override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                    mainHandler.post {
                        if (gen != trafficGeneration) return@post
                        trafficConnecting = false
                        if (trafficSocket === webSocket) trafficSocket = null
                        lastTrafficParseMs = 0L
                        val hadSample = hasTrafficSample
                        hasTrafficSample = false
                        if (hadSample) refreshNotification()
                        scheduleTrafficRetry()
                    }
                }

                override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                    mainHandler.post {
                        if (gen != trafficGeneration) return@post
                        trafficConnecting = false
                        if (trafficSocket === webSocket) trafficSocket = null
                        lastTrafficParseMs = 0L
                        val hadSample = hasTrafficSample
                        hasTrafficSample = false
                        if (hadSample) refreshNotification()
                        scheduleTrafficRetry()
                    }
                }
            })
        } catch (_: Throwable) {
            trafficConnecting = false
        }
    }

    private fun stopTrafficMonitor(refresh: Boolean = false) {
        trafficGeneration++
        trafficConnecting = false
        trafficStartRunnable?.let { mainHandler.removeCallbacks(it) }
        trafficStartRunnable = null
        trafficNotifyRunnable?.let { mainHandler.removeCallbacks(it) }
        trafficNotifyRunnable = null
        trafficRetryRunnable?.let { mainHandler.removeCallbacks(it) }
        trafficRetryRunnable = null
        val socket = trafficSocket
        trafficSocket = null
        if (socket != null) {
            try {
                socket.close(1000, null)
            } catch (_: Throwable) {
            }
        }
        val hadSample = hasTrafficSample
        hasTrafficSample = false
        lastTrafficParseMs = 0L
        latestUp = 0L
        latestDown = 0L
        if (refresh && hadSample) refreshNotification()
    }

    private fun scheduleTrafficRetry() {
        if (trafficRetryRunnable != null) return
        val opts = options()
        if (!foregroundStarted || RoutaVpnState.status != "connected" || !opts.notifyShowSpeed || !isScreenOn) return
        val delay = (3000L shl trafficRetryAttempt.coerceAtMost(3)).coerceAtMost(30000L)
        trafficRetryAttempt++
        val runnable = Runnable {
            trafficRetryRunnable = null
            startTrafficMonitorIfNeeded()
        }
        trafficRetryRunnable = runnable
        mainHandler.postDelayed(runnable, delay)
    }

    private fun scheduleTrafficNotification() {
        if (!foregroundStarted || !isScreenOn) return
        val now = SystemClock.elapsedRealtime()
        val elapsed = now - lastTrafficNotifyMs
        if (elapsed >= 3000L && trafficNotifyRunnable == null) {
            lastTrafficNotifyMs = now
            refreshNotification()
            return
        }
        if (trafficNotifyRunnable == null) {
            val runnable = Runnable {
                trafficNotifyRunnable = null
                if (!isScreenOn || RoutaVpnState.status != "connected") return@Runnable
                lastTrafficNotifyMs = SystemClock.elapsedRealtime()
                refreshNotification()
            }
            trafficNotifyRunnable = runnable
            mainHandler.postDelayed(runnable, (3000L - elapsed).coerceAtLeast(100L))
        }
    }

    private fun onConnectedUi() {
        refreshNotification()
        // Give the core a moment to publish the Clash API before connecting.
        trafficStartRunnable?.let { mainHandler.removeCallbacks(it) }
        val runnable = Runnable {
            trafficStartRunnable = null
            startTrafficMonitorIfNeeded()
        }
        trafficStartRunnable = runnable
        mainHandler.postDelayed(runnable, 700L)
    }

    private fun RoutePrefix.toIpPrefix(): IpPrefix {
        return IpPrefix(InetAddress.getByName(address), prefix)
    }

    private fun InterfaceAddress.toCidr(): String {
        val host = if (address is Inet6Address) {
            Inet6Address.getByAddress(address.address).hostAddress
        } else {
            address.hostAddress
        }
        return "$host/$networkPrefixLength"
    }
}
