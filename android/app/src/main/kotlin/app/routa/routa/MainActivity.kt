package app.routa.routa

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "app.routa/vpn"
        private const val EVENT_CHANNEL = "app.routa/vpn_events"
        private const val DEEP_LINK_CHANNEL = "app.routa/deep_links"
        private const val REQ_VPN_PREPARE = 4001
        private const val REQ_NOTIFICATIONS = 4002
        private const val REQ_PICK_FILE = 4003
        private const val REQ_SAVE_FILE = 4004
    }

    private var pendingDeepLink: String? = null
    private var deepLinkSink: EventChannel.EventSink? = null
    private var vpnStateReceiver: BroadcastReceiver? = null
    private var checkResultReceiver: BroadcastReceiver? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val checkSeq = AtomicInteger(0)
    private val pendingChecks = ConcurrentHashMap<Int, MethodChannel.Result>()
    private var pendingPrepareResult: MethodChannel.Result? = null
    private var pendingPickFileResult: MethodChannel.Result? = null
    private var pendingSaveFileResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null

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
        handleDeepLinkIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleDeepLinkIntent(intent)
    }

    override fun onDestroy() {
        vpnStateReceiver?.let { runCatching { unregisterReceiver(it) } }
        vpnStateReceiver = null
        checkResultReceiver?.let { runCatching { unregisterReceiver(it) } }
        checkResultReceiver = null
        pendingChecks.keys.toList().forEach { completeCheck(it, false, "Activity destroyed") }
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

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPaths" -> {
                result.success(
                    mapOf(
                        "filesDir" to filesDir.absolutePath,
                        "cacheDir" to cacheDir.absolutePath,
                    )
                )
            }
            "prepareVpn" -> {
                requestNotificationPermissionIfNeeded()
                val intent = VpnService.prepare(this)
                if (intent == null) {
                    result.success(true)
                } else {
                    pendingPrepareResult?.success(false)
                    pendingPrepareResult = result
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQ_VPN_PREPARE)
                }
            }
            "startVpn" -> {
                dispatchServiceConfig(call, RoutaVpnService.ACTION_START, startForeground = true)
                result.success(null)
            }
            "reloadVpn" -> {
                dispatchServiceConfig(call, RoutaVpnService.ACTION_RELOAD, startForeground = false)
                result.success(null)
            }
            "updateNodeName" -> {
                val nodeName = call.argument<String>("nodeName") ?: ""
                val existing = RoutaVpnState.readVpnOptions(this)
                RoutaVpnState.saveVpnOptions(
                    this,
                    existing.perAppMode,
                    existing.perAppList,
                    nodeName,
                    existing.language,
                    existing.proxyMode,
                    existing.notifyShowSpeed,
                    existing.notifyShowNode,
                    existing.clashApiPort,
                )
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_UPDATE_DISPLAY
                }
                startService(intent)
                result.success(null)
            }
            "updateVpnDisplay" -> {
                val existing = RoutaVpnState.readVpnOptions(this)
                val nodeName = call.argument<String>("nodeName") ?: ""
                RoutaVpnState.saveVpnOptions(
                    this,
                    existing.perAppMode,
                    existing.perAppList,
                    nodeName.ifEmpty { existing.nodeName },
                    call.argument<String>("language") ?: existing.language,
                    call.argument<String>("proxyMode") ?: existing.proxyMode,
                    call.argument<Boolean>("notifyShowSpeed") ?: existing.notifyShowSpeed,
                    call.argument<Boolean>("notifyShowNode") ?: existing.notifyShowNode,
                    call.argument<Int>("clashApiPort") ?: existing.clashApiPort,
                )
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
                        val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                        val pids = am.runningAppProcesses?.map { it.pid }?.toIntArray()
                            ?: intArrayOf(Process.myPid())
                        val infos = am.getProcessMemoryInfo(pids)
                        var sum = 0L
                        for (info in infos) sum += info.totalPss.toLong() * 1024L
                        sum
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread { result.success(total) }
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
                    completeCheck(id, false, "Configuration check timed out")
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

    private fun dispatchServiceConfig(call: MethodCall, action: String, startForeground: Boolean) {
        val configJson = call.argument<String>("configJson") ?: ""
        val perAppMode = call.argument<String>("perAppMode") ?: "off"
        val perAppList = call.argument<List<String>>("perAppList") ?: emptyList()
        val nodeName = call.argument<String>("nodeName") ?: ""
        val language = call.argument<String>("language") ?: "zh"
        val proxyMode = call.argument<String>("proxyMode") ?: "rule"
        val notifyShowSpeed = call.argument<Boolean>("notifyShowSpeed") ?: true
        val notifyShowNode = call.argument<Boolean>("notifyShowNode") ?: true
        val clashApiPort = call.argument<Int>("clashApiPort") ?: 9090

        val cfgFile = RoutaVpnState.lastConfigFile(this)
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
        )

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
                val cb = pendingPrepareResult
                pendingPrepareResult = null
                cb?.success(resultCode == Activity.RESULT_OK)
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
                    val text = try {
                        contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread { cb?.success(text) }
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
                    val savedUri = try {
                        contentResolver.openOutputStream(uri)?.bufferedWriter(Charsets.UTF_8)?.use {
                            it.write(content)
                            it.flush()
                        }
                        uri.lastPathSegment ?: uri.toString()
                    } catch (_: Throwable) {
                        null
                    }
                    runOnUiThread { cb?.success(savedUri) }
                }
            }
        }
    }
}
