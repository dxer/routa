package app.routa.routa

/// Minimal localization helper for the Android process layer.
///
/// Mirrors the Dart side: every string has a Chinese source and an English
/// fallback. Additional languages can be added here without touching the
/// notification / tile building code.
object RoutaStrings {
    fun tr(language: String, zh: String, en: String): String =
        if (language == "en") en else zh

    fun stateConnecting(language: String) = tr(language, "正在连接", "Connecting")
    fun stateConnected(language: String) = tr(language, "已连接", "Connected")
    fun stateDisconnecting(language: String) = tr(language, "正在断开", "Disconnecting")

    fun mode(language: String, proxyMode: String): String = when (proxyMode) {
        "global" -> tr(language, "全局模式", "Global")
        "direct" -> tr(language, "直连模式", "Direct")
        else -> tr(language, "规则模式", "Rule")
    }

    fun actionDisconnect(language: String) = tr(language, "断开连接", "Disconnect")
    fun actionCycleMode(language: String) = tr(language, "切换模式", "Switch mode")
    fun channelName(language: String) = tr(language, "Routa VPN 状态", "Routa VPN status")
    fun channelDescription(language: String) = tr(language, "VPN 连接状态与实时速率", "VPN connection status and live speed")

    fun tileConnected(language: String, nodeName: String): String =
        nodeName.ifEmpty { tr(language, "已连接", "Connected") }
    fun tileConnecting(language: String) = tr(language, "正在连接…", "Connecting…")
    fun tileDisconnecting(language: String) = tr(language, "正在断开…", "Stopping…")
    fun tileOff(language: String) = tr(language, "已关闭", "Off")

    fun configCheckTimeout(language: String) = tr(language, "配置校验超时", "Configuration check timed out")
    fun activityDestroyed(language: String) = tr(language, "页面已关闭", "Activity destroyed")
}
