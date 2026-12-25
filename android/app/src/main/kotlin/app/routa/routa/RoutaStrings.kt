package app.routa.routa

/// Minimal localization helper for the Android process layer.
///
/// Strings are generated from the shared ARB catalogs into
/// [RoutaStringsData] by `tools/gen_native_l10n.py`, so adding a language only
/// requires adding its ARB file and re-running the generator.
object RoutaStrings {
    private fun lookup(language: String, key: String): String {
        val lang = language.trim().lowercase().substringBefore('-')
        return RoutaStringsData.strings[lang]?.get(key)
            ?: RoutaStringsData.strings["en"]?.get(key)
            ?: RoutaStringsData.strings["zh"]?.get(key)
            ?: key
    }

    fun stateConnecting(language: String) = lookup(language, "native_state_connecting")
    fun stateConnected(language: String) = lookup(language, "native_state_connected")
    fun stateDisconnecting(language: String) = lookup(language, "native_state_disconnecting")

    fun mode(language: String, proxyMode: String): String = when (proxyMode) {
        "global" -> lookup(language, "native_mode_global")
        "direct" -> lookup(language, "native_mode_direct")
        else -> lookup(language, "native_mode_auto")
    }

    fun actionDisconnect(language: String) = lookup(language, "native_action_disconnect")
    fun actionCycleMode(language: String) = lookup(language, "native_action_cycle_mode")
    fun channelName(language: String) = lookup(language, "native_channel_name")
    fun channelDescription(language: String) = lookup(language, "native_channel_description")

    fun tileConnected(language: String, nodeName: String): String =
        nodeName.ifEmpty { lookup(language, "native_state_connected") }
    fun tileConnecting(language: String) = lookup(language, "native_tile_connecting")
    fun tileDisconnecting(language: String) = lookup(language, "native_tile_disconnecting")
    fun tileOff(language: String) = lookup(language, "native_tile_off")

    fun configCheckTimeout(language: String) = lookup(language, "native_config_check_timeout")
    fun activityDestroyed(language: String) = lookup(language, "native_activity_destroyed")

    fun vpnServiceCrashed(language: String) = lookup(language, "native_vpn_service_crashed")
    fun vpnServiceRepeatedRestart(language: String) =
        lookup(language, "native_vpn_repeated_restart")
}
