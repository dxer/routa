package app.routa.routa

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import android.util.LruCache
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "app.routa/vpn"
        private const val EVENT_CHANNEL = "app.routa/vpn_events"
        private const val DEEP_LINK_CHANNEL = "app.routa/deep_links"
        private const val ACTION_CHANNEL = "app.routa/vpn_actions"
        private const val REQ_VPN_PREPARE = 4001
        private const val REQ_NOTIFICATIONS = 4002
        private const val REQ_PICK_FILE = 4003
        private const val REQ_SAVE_FILE = 4004
    }

    private var pendingDeepLink: String? = null
    private var deepLinkSink: EventChannel.EventSink? = null
    private var pendingAction: String? = null
    private var actionSink: EventChannel.EventSink? = null
    private var vpnStateReceiver: BroadcastReceiver? = null
    private var checkResultReceiver: BroadcastReceiver? = null
    private var modeChangedReceiver: BroadcastReceiver? = null
    private var networkChangedReceiver: BroadcastReceiver? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val checkSeq = AtomicInteger(0)
    private val pendingChecks = ConcurrentHashMap<Int, MethodChannel.Result>()
    private val iconExecutor = Executors.newFixedThreadPool(2)
    private val appIconCache = object : LruCache<String, ByteArray>(4 * 1024 * 1024) {
        override fun sizeOf(key: String, value: ByteArray): Int = value.size
    }
    private var pendingPrepareResult: MethodChannel.Result? = null
    private var pendingPickFileResult: MethodChannel.Result? = null
    private var pendingSaveFileResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var releaseUiInBackground: Boolean = false
    private var activityStarted: Boolean = false
    private var externalActivityTransition: Boolean = false
    private var backgroundReleaseRunnable: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        RoutaVpnState.bindContext(this)
        RoutaVpnState.normalizeStale(this)

        vpnStateReceiver?.let { runCatching { unregisterReceiver(it) } }
        val stateReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != RoutaVpnState.ACTION_STATE_CHANGED) return
                RoutaVpnState.syncFromDisk(this@MainActivity)
                RoutaVpnState.notifyLocalListeners()
            }
        }
        vpnStateReceiver = stateReceiver
        ContextCompat.registerReceiver(
            this,
            stateReceiver,
            IntentFilter(RoutaVpnState.ACTION_STATE_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    RoutaVpnState.eventSink = events
                    events?.success(RoutaVpnState.snapshot())
                }

                override fun onCancel(arguments: Any?) {
                    RoutaVpnState.eventSink = null
                }
            })

        checkResultReceiver?.let { runCatching { unregisterReceiver(it) } }
        val resultReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != RoutaVpnService.ACTION_CHECK_RESULT) return
                val id = intent.getIntExtra(RoutaVpnService.EXTRA_REQUEST_ID, -1)
                completeCheck(
                    id,
                    intent.getBooleanExtra(RoutaVpnService.EXTRA_CHECK_OK, false),
                    intent.getStringExtra(RoutaVpnService.EXTRA_CHECK_OUTPUT) ?: "",
                )
            }
        }
        checkResultReceiver = resultReceiver
        ContextCompat.registerReceiver(
            this,
            resultReceiver,
            IntentFilter(RoutaVpnService.ACTION_CHECK_RESULT),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )

        modeChangedReceiver?.let { runCatching { unregisterReceiver(it) } }
        val modeReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != RoutaVpnState.ACTION_MODE_CHANGED) return
                val mode = intent.getStringExtra(RoutaVpnState.EXTRA_PROXY_MODE) ?: return
                val needsReload = intent.getBooleanExtra(RoutaVpnState.EXTRA_NEEDS_RELOAD, false)
                val action = if (needsReload) "setModeReload:$mode" else "setMode:$mode"
                val sink = actionSink
                if (sink != null) {
                    sink.success(action)
                } else {
                    pendingAction = action
                }
            }
        }
        modeChangedReceiver = modeReceiver
        ContextCompat.registerReceiver(
            this,
            modeReceiver,
            IntentFilter(RoutaVpnState.ACTION_MODE_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )

        networkChangedReceiver?.let { runCatching { unregisterReceiver(it) } }
        val networkReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != RoutaVpnState.ACTION_NETWORK_CHANGED) return
                val sink = actionSink
                if (sink != null) {
                    sink.success("networkChanged")
                } else {
                    pendingAction = "networkChanged"
                }
            }
        }
        networkChangedReceiver = networkReceiver
        ContextCompat.registerReceiver(
            this,
            networkReceiver,
            IntentFilter(RoutaVpnState.ACTION_NETWORK_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(::handleMethodCall)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, DEEP_LINK_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    deepLinkSink = events
                    pendingDeepLink?.let {
                        pendingDeepLink = null
                        events?.success(it)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    deepLinkSink = null
                }
            })
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, ACTION_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    actionSink = events
                    pendingAction?.let {
                        pendingAction = null
                        events?.success(it)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    actionSink = null
                }
            })
        handleDeepLinkIntent(intent)
        handleActionIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleDeepLinkIntent(intent)
        handleActionIntent(intent)
    }

    override fun onStart() {
        super.onStart()
        activityStarted = true
        cancelBackgroundRelease()
    }

    override fun onResume() {
        super.onResume()
        externalActivityTransition = false
        cancelBackgroundRelease()
    }

    override fun onStop() {
        super.onStop()
        activityStarted = false
        scheduleBackgroundRelease()
    }

    private fun cancelBackgroundRelease() {
        backgroundReleaseRunnable?.let { mainHandler.removeCallbacks(it) }
        backgroundReleaseRunnable = null
    }

    private fun scheduleBackgroundRelease() {
        cancelBackgroundRelease()
        if (!releaseUiInBackground || externalActivityTransition) return
        if (isChangingConfigurations) return
        if (RoutaVpnState.status != "connected") return
        val runnable = Runnable {
            backgroundReleaseRunnable = null
            if (activityStarted || externalActivityTransition || isChangingConfigurations) return@Runnable
            if (!releaseUiInBackground || RoutaVpnState.status != "connected") return@Runnable
            Process.killProcess(Process.myPid())
        }
        backgroundReleaseRunnable = runnable
        mainHandler.postDelayed(runnable, 2500L)
    }

    override fun startActivity(intent: Intent?) {
        externalActivityTransition = true
        super.startActivity(intent)
    }

    override fun startActivity(intent: Intent?, options: Bundle?) {
        externalActivityTransition = true
        super.startActivity(intent, options)
    }

    override fun startActivityForResult(intent: Intent?, requestCode: Int) {
        externalActivityTransition = true
        super.startActivityForResult(intent, requestCode)
    }

    override fun startActivityForResult(intent: Intent?, requestCode: Int, options: Bundle?) {
        externalActivityTransition = true
        super.startActivityForResult(intent, requestCode, options)
    }

    private fun handleActionIntent(intent: Intent?) {
        if (intent?.action != RoutaVpnService.ACTION_CYCLE_MODE) return
        intent.action = Intent.ACTION_MAIN
        val sink = actionSink
        if (sink != null) {
            sink.success("cycleMode")
        } else {
            pendingAction = "cycleMode"
        }
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= ComponentCallbacks2.TRIM_MEMORY_BACKGROUND) {
            appIconCache.evictAll()
        }
    }

    override fun onDestroy() {
        vpnStateReceiver?.let { runCatching { unregisterReceiver(it) } }
        vpnStateReceiver = null
        checkResultReceiver?.let { runCatching { unregisterReceiver(it) } }
        checkResultReceiver = null
        modeChangedReceiver?.let { runCatching { unregisterReceiver(it) } }
        modeChangedReceiver = null
        networkChangedReceiver?.let { runCatching { unregisterReceiver(it) } }
        networkChangedReceiver = null
        appIconCache.evictAll()
        iconExecutor.shutdownNow()
        val language = RoutaVpnState.readVpnOptions(this).language
        pendingChecks.keys.toList().forEach {
            completeCheck(it, false, RoutaStrings.activityDestroyed(language))
        }
        super.onDestroy()
    }

    private fun handleDeepLinkIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val data = intent.data ?: return
        val scheme = data.scheme?.lowercase() ?: return
        if (scheme != "routa" && scheme != "clash") return
        val link = data.toString()
        val sink = deepLinkSink
        if (sink != null) {
            sink.success(link)
        } else {
            pendingDeepLink = link
        }
    }

    private fun readOwnProcessMemory(): Pair<Long, Map<String, Long>> {
        val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
        val pkg = packageName
        val myUid = Process.myUid()
        // runningAppProcesses can return other apps' processes; only sum this
        // app's UI and :vpn processes (same UID and package prefix).
        val own = am.runningAppProcesses.orEmpty()
            .asSequence()
            .filter {
                it.uid == myUid &&
                    (it.processName == pkg || it.processName.startsWith("$pkg:"))
            }
            .distinctBy { it.pid }
            .toList()
        val names = mutableListOf<String>()
        val pids = mutableListOf<Int>()
        for (process in own) {
            names.add(process.processName)
            pids.add(process.pid)
        }
        if (pids.isEmpty()) {
            names.add(pkg)
            pids.add(Process.myPid())
        }
        val infos = am.getProcessMemoryInfo(pids.toIntArray())
        val byProcess = mutableMapOf<String, Long>()
        var total = 0L
        for (i in infos.indices) {
            val bytes = infos[i].totalPss.toLong() * 1024L
            total += bytes
            val name = names.getOrNull(i) ?: continue
            byProcess[name] = (byProcess[name] ?: 0L) + bytes
        }
        return total to byProcess
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setBackgroundRelease" -> {
                releaseUiInBackground = call.argument<Boolean>("enabled") ?: false
                if (!releaseUiInBackground) cancelBackgroundRelease()
                result.success(null)
            }
            "getPaths" -> {
                result.success(
                    mapOf(
                        "filesDir" to filesDir.absolutePath,
                        "cacheDir" to cacheDir.absolutePath,
                    )
                )
            }
            "prepareVpn" -> {
                val intent = VpnService.prepare(this)
                if (intent == null) {
                    requestNotificationPermissionIfNeeded()
                    result.success(true)
                } else {
                    pendingPrepareResult?.success(false)
                    pendingPrepareResult = result
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQ_VPN_PREPARE)
                }
            }
            "startVpn" -> {
                dispatchServiceConfig(call, RoutaVpnService.ACTION_START, startForeground = true, result = result)
            }
            "reloadVpn" -> {
                dispatchServiceConfig(call, RoutaVpnService.ACTION_RELOAD, startForeground = false, result = result)
            }
            "updateNodeName" -> {
                val nodeName = call.argument<String>("nodeName") ?: ""
                RoutaVpnState.updateVpnOptions(this) { it.copy(nodeName = nodeName) }
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_UPDATE_DISPLAY
                }
                startService(intent)
                result.success(null)
            }
            "updateVpnDisplay" -> {
                val nodeName = call.argument<String>("nodeName") ?: ""
                RoutaVpnState.updateVpnOptions(this) { existing ->
                    existing.copy(
                        nodeName = nodeName.ifEmpty { existing.nodeName },
                        language = call.argument<String>("language") ?: existing.language,
                        proxyMode = call.argument<String>("proxyMode") ?: existing.proxyMode,
                        notifyShowSpeed = call.argument<Boolean>("notifyShowSpeed") ?: existing.notifyShowSpeed,
                        notifyShowNode = call.argument<Boolean>("notifyShowNode") ?: existing.notifyShowNode,
                        clashApiPort = call.argument<Int>("clashApiPort") ?: existing.clashApiPort,
                        clashApiSecret = call.argument<String>("clashApiSecret") ?: existing.clashApiSecret,
                    )
                }
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_UPDATE_DISPLAY
                }
                startService(intent)
                result.success(null)
            }
            "stopVpn" -> {
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_STOP
                }
                startService(intent)
                result.success(null)
            }
            "getSdkInt" -> {
                result.success(Build.VERSION.SDK_INT)
            }
            "getMemoryInfo" -> {
                thread(name = "routa-memory-info") {
                    val total = try {
                        readOwnProcessMemory().first
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread {
                        if (!isFinishing && !isDestroyed) {
                            runCatching { result.success(total) }
                        }
                    }
                }
            }
            "getMemoryBreakdown" -> {
                thread(name = "routa-memory-breakdown") {
                    val breakdown = try {
                        val (total, processes) = readOwnProcessMemory()
                        val pkg = packageName
                        mapOf(
                            "total" to total,
                            "ui" to processes[pkg],
                            "vpn" to processes["$pkg:vpn"],
                        )
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread {
                        if (!isFinishing && !isDestroyed) {
                            runCatching { result.success(breakdown) }
                        }
                    }
                }
            }
            "getStatus" -> {
                RoutaVpnState.normalizeStale(this)
                result.success(RoutaVpnState.snapshot())
            }
            "checkConfig" -> {
                val configJson = call.argument<String>("configJson") ?: ""
                val id = checkSeq.incrementAndGet()
                pendingChecks[id] = result
                mainHandler.postDelayed({
                    completeCheck(
                        id,
                        false,
                        RoutaStrings.configCheckTimeout(RoutaVpnState.readVpnOptions(this).language),
                    )
                }, 20_000L)
                thread(name = "routa-check-config") {
                    try {
                        val dir = RoutaVpnState.lastConfigFile(this).parentFile
                        val tmp = File(dir, "check-$id.json")
                        tmp.writeText(configJson)
                        runOnUiThread {
                            try {
                                val intent = Intent(this, RoutaVpnService::class.java).apply {
                                    action = RoutaVpnService.ACTION_CHECK_CONFIG
                                    putExtra(RoutaVpnService.EXTRA_CONFIG_PATH, tmp.absolutePath)
                                    putExtra(RoutaVpnService.EXTRA_REQUEST_ID, id)
                                }
                                startService(intent)
                            } catch (t: Throwable) {
                                try {
                                    tmp.delete()
                                } catch (_: Throwable) {
                                }
                                completeCheck(id, false, t.message ?: t.toString())
                            }
                        }
                    } catch (t: Throwable) {
                        runOnUiThread { completeCheck(id, false, t.message ?: t.toString()) }
                    }
                }
            }
            "getAppVersion" -> {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(packageName, 0)
                val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    info.longVersionCode
                } else {
                    @Suppress("DEPRECATION")
                    info.versionCode.toLong()
                }
                result.success(
                    mapOf(
                        "versionName" to (info.versionName ?: "1.0.0"),
                        "versionCode" to code,
                    )
                )
            }
            "verifyUpdateApk" -> {
                val path = call.argument<String>("path") ?: ""
                val sha256 = (call.argument<String>("sha256") ?: "").trim().lowercase()
                thread(name = "routa-verify-apk") {
                    val res = verifyUpdateApkFile(path, sha256)
                    runOnUiThread { result.success(res) }
                }
            }
            "installApk" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(installUpdateApk(path))
            }
            "areNotificationsEnabled" -> {
                val enabled = try {
                    NotificationManagerCompat.from(this).areNotificationsEnabled()
                } catch (_: Throwable) {
                    true
                }
                result.success(enabled)
            }
            "openNotificationSettings" -> {
                val opened = try {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        }
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    }
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    true
                } catch (_: Throwable) {
                    try {
                        startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                        true
                    } catch (_: Throwable) {
                        false
                    }
                }
                result.success(opened)
            }
            "openVpnSettings" -> {
                val opened = try {
                    startActivity(Intent(Settings.ACTION_VPN_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    true
                } catch (_: Throwable) {
                    try {
                        startActivity(Intent(Settings.ACTION_WIRELESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        true
                    } catch (_: Throwable) {
                        false
                    }
                }
                result.success(opened)
            }
            "openExternalUrl" -> {
                val url = call.argument<String>("url") ?: ""
                val uri = try {
                    Uri.parse(url)
                } catch (_: Throwable) {
                    null
                }
                if (uri == null || !(uri.scheme == "http" || uri.scheme == "https")) {
                    result.success(false)
                } else {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (_: Throwable) {
                        result.success(false)
                    }
                }
            }
            "getInstalledApps" -> {
                thread(name = "routa-list-apps") {
                    val pm = packageManager
                    val apps = pm.getInstalledApplications(PackageManager.GET_META_DATA)
                        .filter { it.packageName != packageName }
                        .map { info ->
                            val isSystem = (info.flags and ApplicationInfo.FLAG_SYSTEM) != 0
                            val label = try {
                                pm.getApplicationLabel(info).toString()
                            } catch (_: Throwable) {
                                info.packageName
                            }
                            mapOf(
                                "packageName" to info.packageName,
                                "label" to label,
                                "isSystem" to isSystem,
                            )
                        }
                        .sortedWith(compareBy({ it["isSystem"] == true }, { (it["label"] as String).lowercase() }))
                    runOnUiThread { result.success(apps) }
                }
            }
            "getAppIcon" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                if (pkg.isEmpty()) {
                    result.success(null)
                    return
                }
                val cached = appIconCache.get(pkg)
                if (cached != null) {
                    result.success(cached)
                    return
                }
                if (iconExecutor.isShutdown) {
                    result.success(null)
                    return
                }
                iconExecutor.execute {
                    val bytes = appIconCache.get(pkg) ?: try {
                        val drawable = packageManager.getApplicationIcon(pkg)
                        val size = 96
                        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                        val canvas = Canvas(bitmap)
                        drawable.setBounds(0, 0, size, size)
                        drawable.draw(canvas)
                        val out = ByteArrayOutputStream()
                        bitmap.compress(Bitmap.CompressFormat.PNG, 92, out)
                        bitmap.recycle()
                        out.toByteArray().also { data ->
                            appIconCache.put(pkg, data)
                        }
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread {
                        if (!isFinishing && !isDestroyed) {
                            runCatching { result.success(bytes) }
                        }
                    }
                }
            }
            "getSystemAccentColor" -> {
                var color: Int? = null
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    try {
                        val tv = android.util.TypedValue()
                        val id = android.R.color.system_accent1_500
                        resources.getValue(id, tv, true)
                        color = if (tv.type >= android.util.TypedValue.TYPE_FIRST_COLOR_INT &&
                            tv.type <= android.util.TypedValue.TYPE_LAST_COLOR_INT
                        ) tv.data else ContextCompat.getColor(this, id)
                    } catch (_: Throwable) {
                        color = try {
                            ContextCompat.getColor(this, android.R.color.system_accent1_500)
                        } catch (_: Throwable) {
                            null
                        }
                    }
                }
                result.success(color)
            }
            "pickTextFile" -> {
                pendingPickFileResult?.success(null)
                pendingPickFileResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf("text/*", "application/json", "application/x-yaml", "application/yaml", "application/octet-stream"),
                    )
                }
                @Suppress("DEPRECATION")
                startActivityForResult(intent, REQ_PICK_FILE)
            }
            "saveTextFile" -> {
                val suggestedName = call.argument<String>("suggestedName") ?: "routa-export.txt"
                val content = call.argument<String>("content") ?: ""
                pendingSaveFileResult?.success(null)
                pendingSaveFileResult = result
                pendingSaveContent = content
                val mime = if (suggestedName.endsWith(".json", ignoreCase = true)) "application/json" else "text/plain"
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mime
                    putExtra(Intent.EXTRA_TITLE, suggestedName)
                }
                @Suppress("DEPRECATION")
                startActivityForResult(intent, REQ_SAVE_FILE)
            }
            else -> result.notImplemented()
        }
    }

    private fun completeCheck(id: Int, ok: Boolean, output: String) {
        val pending = pendingChecks.remove(id) ?: return
        mainHandler.post {
            pending.success(mapOf("ok" to ok, "output" to output))
        }
    }

    private fun dispatchServiceConfig(
        call: MethodCall,
        action: String,
        startForeground: Boolean,
        result: MethodChannel.Result,
    ) {
        val configJson = call.argument<String>("configJson") ?: ""
        val perAppMode = call.argument<String>("perAppMode") ?: "off"
        val perAppList = call.argument<List<String>>("perAppList") ?: emptyList()
        val nodeName = call.argument<String>("nodeName") ?: ""
        val language = call.argument<String>("language") ?: "zh"
        val proxyMode = call.argument<String>("proxyMode") ?: "rule"
        val notifyShowSpeed = call.argument<Boolean>("notifyShowSpeed") ?: true
        val notifyShowNode = call.argument<Boolean>("notifyShowNode") ?: true
        val clashApiPort = call.argument<Int>("clashApiPort") ?: 9090
        val clashApiSecret = call.argument<String>("clashApiSecret") ?: ""
        val cfgFile = RoutaVpnState.lastConfigFile(this)

        // Config can be large; write it off the main thread before starting the
        // VPN service so the UI thread stays responsive during connect/reload.
        thread(name = "routa-write-config") {
            try {
                cfgFile.writeText(configJson)
                RoutaVpnState.saveVpnOptions(
                    this,
                    perAppMode,
                    perAppList,
                    nodeName,
                    language,
                    proxyMode,
                    notifyShowSpeed,
                    notifyShowNode,
                    clashApiPort,
                    clashApiSecret,
                )
            } catch (t: Throwable) {
                runOnUiThread { result.error("CONFIG_WRITE", t.message ?: t.toString(), null) }
                return@thread
            }
            runOnUiThread {
                try {
                    val intent = Intent(this, RoutaVpnService::class.java).apply {
                        this.action = action
                        putExtra(RoutaVpnService.EXTRA_CONFIG_PATH, cfgFile.absolutePath)
                        putExtra(RoutaVpnService.EXTRA_NODE_NAME, nodeName)
                        putExtra(RoutaVpnService.EXTRA_PER_APP_MODE, perAppMode)
                        putStringArrayListExtra(RoutaVpnService.EXTRA_PER_APP_LIST, ArrayList(perAppList))
                    }
                    if (startForeground) {
                        ContextCompat.startForegroundService(this, intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                } catch (t: Throwable) {
                    result.error("SERVICE_START", t.message ?: t.toString(), null)
                }
            }
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_NOTIFICATIONS,
                )
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_VPN_PREPARE -> {
                val granted = resultCode == Activity.RESULT_OK
                if (granted) requestNotificationPermissionIfNeeded()
                val cb = pendingPrepareResult
                pendingPrepareResult = null
                cb?.success(granted)
            }
            REQ_PICK_FILE -> {
                val cb = pendingPickFileResult
                pendingPickFileResult = null
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    cb?.success(null)
                    return
                }
                thread(name = "routa-read-file") {
                    try {
                        val stream = contentResolver.openInputStream(uri)
                            ?: throw IllegalStateException("Cannot open file stream")
                        val text = stream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                        runOnUiThread { cb?.success(text) }
                    } catch (t: Throwable) {
                        runOnUiThread { cb?.error("IO_ERROR", t.message ?: t.toString(), null) }
                    }
                }
            }
            REQ_SAVE_FILE -> {
                val cb = pendingSaveFileResult
                val content = pendingSaveContent
                pendingSaveFileResult = null
                pendingSaveContent = null
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null || content == null) {
                    cb?.success(null)
                    return
                }
                thread(name = "routa-write-file") {
                    try {
                        val stream = contentResolver.openOutputStream(uri)
                            ?: throw IllegalStateException("Cannot open output stream")
                        stream.bufferedWriter(Charsets.UTF_8).use {
                            it.write(content)
                            it.flush()
                        }
                        val savedUri = uri.lastPathSegment ?: uri.toString()
                        runOnUiThread { cb?.success(savedUri) }
                    } catch (t: Throwable) {
                        runOnUiThread { cb?.error("IO_ERROR", t.message ?: t.toString(), null) }
                    }
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun verifyUpdateApkFile(path: String, expectedSha256: String): Map<String, Any?> {
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            return mapOf("ok" to false, "error" to "file_missing")
        }
        return try {
            if (expectedSha256.isNotEmpty()) {
                val md = MessageDigest.getInstance("SHA-256")
                file.inputStream().use { input ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buf)
                        if (read <= 0) break
                        md.update(buf, 0, read)
                    }
                }
                val actual = sha256Hex(md.digest())
                if (actual != expectedSha256) {
                    return mapOf("ok" to false, "error" to "sha256_mismatch")
                }
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_SIGNATURES
            }
            val archive = packageManager.getPackageArchiveInfo(file.absolutePath, flags)
                ?: return mapOf("ok" to false, "error" to "invalid_apk")
            if (archive.packageName != packageName) {
                return mapOf("ok" to false, "error" to "package_mismatch")
            }
            val appInfo = packageManager.getPackageInfo(packageName, flags)
            val archiveSigners = signerDigests(archive)
            val appSigners = signerDigests(appInfo)
            if (archiveSigners.isEmpty() || appSigners.isEmpty() || archiveSigners != appSigners) {
                return mapOf("ok" to false, "error" to "signature_mismatch")
            }
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                archive.longVersionCode
            } else {
                archive.versionCode.toLong()
            }
            mapOf(
                "ok" to true,
                "versionName" to (archive.versionName ?: ""),
                "versionCode" to code,
            )
        } catch (_: Throwable) {
            mapOf("ok" to false, "error" to "verify_error")
        }
    }

    private fun signerDigests(info: PackageInfo): Set<String> {
        val sigs: Array<Signature> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners ?: emptyArray()
        } else {
            @Suppress("DEPRECATION")
            info.signatures ?: emptyArray()
        }
        val md = MessageDigest.getInstance("SHA-256")
        return sigs.map { sig ->
            md.reset()
            sha256Hex(md.digest(sig.toByteArray()))
        }.toSet()
    }

    private fun sha256Hex(bytes: ByteArray): String {
        val sb = StringBuilder(bytes.size * 2)
        for (b in bytes) {
            val v = b.toInt() and 0xFF
            sb.append("0123456789abcdef"[v ushr 4])
            sb.append("0123456789abcdef"[v and 0x0F])
        }
        return sb.toString()
    }

    private fun installUpdateApk(path: String): Map<String, Any?> {
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            return mapOf("status" to "error", "error" to "file_missing")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            try {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    )
                )
            } catch (_: Throwable) {
            }
            return mapOf("status" to "needs_permission")
        }
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            mapOf("status" to "started")
        } catch (t: Throwable) {
            mapOf("status" to "error", "error" to (t.message ?: "install_failed"))
        }
    }

}
