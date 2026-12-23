package app.routa.routa

import android.app.PendingIntent
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.core.content.ContextCompat

class RoutaTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        RoutaVpnState.bindContext(this)
        RoutaVpnState.normalizeStale(this)
        refreshTile()
    }

    override fun onClick() {
        super.onClick()
        RoutaVpnState.bindContext(this)
        RoutaVpnState.normalizeStale(this)
        when (RoutaVpnState.status) {
            "connected", "connecting" -> {
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_STOP
                }
                startService(intent)
            }
            else -> {
                if (VpnService.prepare(this) != null) {
                    openMainActivity()
                    return
                }
                val cfgFile = RoutaVpnState.lastConfigFile(this)
                if (!cfgFile.exists()) {
                    openMainActivity()
                    return
                }
                val opts = RoutaVpnState.readVpnOptions(this)
                val intent = Intent(this, RoutaVpnService::class.java).apply {
                    action = RoutaVpnService.ACTION_START
                    putExtra(RoutaVpnService.EXTRA_CONFIG_PATH, cfgFile.absolutePath)
                    putExtra(RoutaVpnService.EXTRA_NODE_NAME, opts.nodeName)
                    putExtra(RoutaVpnService.EXTRA_PER_APP_MODE, opts.perAppMode)
                    putStringArrayListExtra(RoutaVpnService.EXTRA_PER_APP_LIST, ArrayList(opts.perAppList))
                }
                ContextCompat.startForegroundService(this, intent)
            }
        }
        refreshTile()
    }

    private fun openMainActivity() {
        val launch = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pi = PendingIntent.getActivity(
                this,
                100,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(launch)
        }
    }

    private fun refreshTile() {
        val tile = qsTile ?: return
        tile.state = when (RoutaVpnState.status) {
            "connected" -> Tile.STATE_ACTIVE
            "connecting", "disconnecting" -> Tile.STATE_UNAVAILABLE
            else -> Tile.STATE_INACTIVE
        }
        tile.label = "Routa"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val language = RoutaVpnState.readVpnOptions(this).language
            tile.subtitle = when (RoutaVpnState.status) {
                "connected" -> RoutaStrings.tileConnected(language, RoutaVpnState.activeNodeName)
                "connecting" -> RoutaStrings.tileConnecting(language)
                "disconnecting" -> RoutaStrings.tileDisconnecting(language)
                else -> RoutaStrings.tileOff(language)
            }
        }
        tile.updateTile()
    }
}
