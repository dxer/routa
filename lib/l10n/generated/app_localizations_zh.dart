// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String imported_arg0_groups_arg1_rules_22fdf7(String arg0, String arg1) {
    return ' · 导入 $arg0 个节点组 / $arg1 条规则';
  }

  @override
  String get auth_key_tskey_empty_to_clear_a8b84f => 'Auth Key（tskey-…，留空清除）';

  @override
  String get dns_url_https_tls_udp_ip_1fb4df =>
      'DNS 地址（https:// / tls:// / udp:// / 纯 IP）';

  @override
  String get dns_test_failed_no_preset_is_reachab_79e1bb =>
      'DNS 测速失败：预设服务器均不可达';

  @override
  String get dns_leak_protection_2a98fe => 'DNS 防泄露';

  @override
  String get exit_node_name_or_ip_empty_to_disabl_51b829 =>
      'Exit Node 名称或 IP（留空关闭）';

  @override
  String get gplv3_hiddify_sing_box_no_telemetry_a48c53 =>
      'GPLv3 · 基于 hiddify-sing-box · 零遥测';

  @override
  String get github_releases_api_or_manifest_json_679778 =>
      'GitHub Releases API 或 JSON 清单（留空禁用）';

  @override
  String get http_204_urls_need_fewer_handshakes_c0a9cd =>
      'HTTP 204 地址握手更少、测速更快；HTTPS 更严格但延迟会偏高。默认地址已优先使用 HTTP。';

  @override
  String invalid_json_arg0_2d098b(String arg0) {
    return 'JSON 无效：$arg0';
  }

  @override
  String get mtu_range_1280_9000_badbb1 => 'MTU 范围 1280–9000';

  @override
  String get mtu_1280_9000_b842a0 => 'MTU（1280–9000）';

  @override
  String get outbound_json_cc9eaa => 'Outbound JSON';

  @override
  String get routa_collects_no_usage_analytics_de_abe32f =>
      'Routa 不收集使用统计、设备标识或行为数据，也不包含第三方分析或广告 SDK。';

  @override
  String get tls_certificate_verification_failed_343fa2 =>
      'TLS 证书校验失败，请检查节点 SNI / 证书配置或系统时间。';

  @override
  String get tun_mode_04852f => 'TUN 模式';

  @override
  String get tailscale_is_compiled_into_the_core_0967c0 =>
      'Tailscale 由订阅配置编译为内核出站，修改后重新连接生效。';

  @override
  String get ui_process_vpn_process_pss_559fbf => 'UI 进程 + :vpn 进程 PSS';

  @override
  String get ui_process_routa_core_exe_working_se_e34a5b =>
      'UI 进程 + routa-core.exe 工作集';

  @override
  String get vpn_for_tunneling_notifications_for_76b677 =>
      'VPN 用于承载代理；通知用于显示连接状态与速率；相机仅用于扫码；已安装应用列表用于分应用代理与应用分流（图标按需读取、不上传）；安装权限用于应用内更新。';

  @override
  String get webdav_sync_752f9c => 'WebDAV 同步';

  @override
  String get webdav_url_b89dce => 'WebDAV 地址';

  @override
  String get webdav_password_314dcb => 'WebDAV 密码';

  @override
  String get webdav_username_bbd6b8 => 'WebDAV 用户名';

  @override
  String get webdav_authentication_failed_fa31de => 'WebDAV 认证失败，请检查用户名与密码';

  @override
  String get webdav_connection_ok_71126c => 'WebDAV 连接正常';

  @override
  String get tun_mode_on_windows_creates_a_virtua_a8d6f9 =>
      'Windows TUN 模式会创建虚拟网卡，需要以管理员身份重启 Routa。是否立即重启？';

  @override
  String get tun_mode_on_windows_requires_adminis_43be45 =>
      'Windows TUN 模式需要管理员权限，请在「设置 → 高级连接」中以管理员身份重启。';

  @override
  String get invalid_server_port_5d2a73 => 'server_port 无效';

  @override
  String get sing_box_outbounds_3c531d => 'sing-box 出站列表';

  @override
  String get en_7b333c => 'zh-CN';

  @override
  String arg0_nodes_217302(String arg0) {
    return '$arg0 个节点';
  }

  @override
  String arg0_subscriptions_arg1_nodes_c366d4(String arg0, String arg1) {
    return '$arg0 个订阅 · $arg1 个节点';
  }

  @override
  String arg0_scenes_a7f759(String arg0) {
    return '$arg0 场景';
  }

  @override
  String arg0_d_left_ddc2ec(String arg0) {
    return '$arg0 天后到期';
  }

  @override
  String arg0_custom_rules_cafa9a(String arg0) {
    return '$arg0 条自定义规则';
  }

  @override
  String the_snapshot_from_arg0_will_replace_9088b7(String arg0) {
    return '$arg0 的快照将覆盖当前配置（恢复前会再次保存当前状态）。';
  }

  @override
  String arg0_nodes_bf5930(String arg0) {
    return '$arg0 节点';
  }

  @override
  String arg0_nodes_lowest_latency_cf4b66(String arg0) {
    return '$arg0 节点 · 自动选择最低延迟';
  }

  @override
  String get upload_983a55 => '上传';

  @override
  String get upload_392181 => '上传到云端';

  @override
  String last_synced_arg0_965546(String arg0) {
    return '上次同步：$arg0';
  }

  @override
  String last_update_failed_arg0_85eb8a(String arg0) {
    return '上次更新失败：$arg0';
  }

  @override
  String get download_db4ce6 => '下载';

  @override
  String get loading_0afa9b => '下载中';

  @override
  String get download_install_fe95ce => '下载并安装';

  @override
  String get none_fa470b => '不使用';

  @override
  String get unsupported_type_7fa2f2 => '不支持的协议类型';

  @override
  String get bypass_the_proxy_9cdeaf => '不经过代理，直接访问';

  @override
  String get ports_must_be_different_a41763 => '不能与另一个端口相同';

  @override
  String get cannot_be_empty_fedf41 => '不能为空';

  @override
  String get connect_both_devices_to_the_same_wi_c6a25e =>
      '两台设备连接同一 Wi-Fi，一台生成二维码/链接，另一台扫码或粘贴链接即可恢复。分享链接 5 分钟内有效且只能使用一次。';

  @override
  String get strict_dns_9dbdef => '严格 DNS';

  @override
  String get strict_route_cd6e67 => '严格路由';

  @override
  String get theme_99fb78 => '主题';

  @override
  String get this_transfer_link_is_invalid_or_exp_5feaf7 => '二维码/链接已失效或无效';

  @override
  String get qr_code_d1dfac => '二维码分享';

  @override
  String get remote_and_local_timestamps_are_clos_0fb6c7 =>
      '云端与本地时间接近，请手动选择要保留的版本';

  @override
  String get remote_backup_93d3f2 => '云端备份';

  @override
  String get remote_backup_is_newer_timestamp_pol_e338f9 => '云端备份更新（时间戳优先）';

  @override
  String get no_remote_backup_yet_uploaded_local_5429f1 => '云端没有备份，已上传本地配置';

  @override
  String get no_backup_file_exists_on_the_server_a12e72 => '云端还没有备份文件';

  @override
  String get updates_only_while_the_screen_is_on_6812fd => '仅亮屏时刷新，息屏自动暂停';

  @override
  String arg0_proxied_00495f(String arg0) {
    return '仅代理 $arg0 个应用';
  }

  @override
  String get proxy_selected_apps_only_559534 => '仅代理所选应用';

  @override
  String get only_connects_when_you_ask_d1ba60 => '仅在你主动操作时联网';

  @override
  String get available_only_19cb4f => '仅看可用';

  @override
  String get core_binary_still_not_found_d9dbf4 => '仍未找到内核文件';

  @override
  String get restore_configuration_from_a_json_fi_e5bf0a => '从 JSON 文件恢复配置';

  @override
  String get restore_backup_from_webdav_81e74e => '从 WebDAV 恢复备份？';

  @override
  String get restore_ec3f63 => '从云端恢复';

  @override
  String get import_from_another_device_fbcba7 => '从另一台设备导入';

  @override
  String get import_from_device_4e97c6 => '从另一台设备导入';

  @override
  String get pick_nodes_from_all_subscriptions_adf5e1 => '从所有订阅勾选节点';

  @override
  String get proxy_mode_ecb611 => '代理模式';

  @override
  String get restart_as_admin_ae9231 => '以管理员重启';

  @override
  String get transport_abb6f3 => '传输';

  @override
  String get e_g_10_0_0_0_8_e5741d => '例如 10.0.0.0/8';

  @override
  String get e_g_443_or_8000_9000_aa1097 => '例如 443 或 8000:9000';

  @override
  String get e_g_api_example_com_c71560 => '例如 ^api\\.example\\.com\$';

  @override
  String get e_g_api_example_com_5c0105 => '例如 api.example.com';

  @override
  String get e_g_chrome_exe_6bce60 => '例如 chrome.exe';

  @override
  String get e_g_com_tencent_mm_1f95fe => '例如 com.tencent.mm';

  @override
  String get e_g_google_5e0d9d => '例如 google';

  @override
  String get e_g_openai_com_09b1fc => '例如 openai.com';

  @override
  String get e_g_my_streaming_rules_2ba480 => '例如 我的流媒体规则';

  @override
  String get e_g_japan_iplc_01_b13695 => '例如 日本 IPLC 01';

  @override
  String get e_g_gaming_ae8744 => '例如 游戏加速';

  @override
  String get e_g_ai_fast_low_rate_jp_us_auto_b7f044 => '例如：AI 专线 / 低倍率 / 日美自动';

  @override
  String get e_g_iplc_or_0_2x_ac4017 => '例如：IPLC 或 0.2x';

  @override
  String get e_g_pin_work_apps_to_japan_b505bd => '例如：给工作软件固定走日本节点';

  @override
  String get save_78ee9d => '保存';

  @override
  String get save_a_json_backup_to_local_files_or_7dd7a8 => '保存 JSON 备份到本机或云盘';

  @override
  String get save_7921fb => '保存修改';

  @override
  String get save_scene_d2ad8d => '保存场景';

  @override
  String get save_app_rule_23c626 => '保存应用规则';

  @override
  String get save_group_6c41c9 => '保存节点组';

  @override
  String get save_rule_a47bb6 => '保存规则';

  @override
  String get keep_b09c3b => '保留份数';

  @override
  String get restarts_the_vpn_connection_when_cha_76cf87 => '修改后会重启 VPN 连接';

  @override
  String modified_arg0_583aaa(String arg0) {
    return '修改时间：$arg0';
  }

  @override
  String get changing_url_or_fetch_settings_re_fe_4616b7 =>
      '修改链接或抓取设置后会自动重新拉取节点';

  @override
  String get disable_subscription_1b5c41 => '停用订阅';

  @override
  String get let_devices_on_your_lan_use_the_mixe_9c2552 => '允许同一局域网设备使用混合端口';

  @override
  String get allow_lan_4f1432 => '允许局域网';

  @override
  String get final_ce9607 => '兜底策略';

  @override
  String get final_policy_a9685b => '兜底策略';

  @override
  String get global_5075eb => '全局';

  @override
  String get global_fa0fe5 => '全局模式';

  @override
  String get global_mode_e5160a => '全局模式';

  @override
  String get all_c719bd => '全部';

  @override
  String get public_key_53e474 => '公钥 (Public Key)';

  @override
  String get about_11b2a4 => '关于';

  @override
  String get keyword_21e15b => '关键词';

  @override
  String get close_3d24bb => '关闭';

  @override
  String get off_4b212d => '关闭';

  @override
  String get closed_cb6b28 => '关闭于';

  @override
  String get when_off_open_it_from_diagnostics_co_e55ba9 => '关闭后仅从诊断与内核进入';

  @override
  String get hide_node_on_lock_screen_and_notific_e14a68 => '关闭后锁屏与通知栏不显示节点';

  @override
  String get minimize_to_tray_on_close_6e2cdc => '关闭时最小化到托盘';

  @override
  String get memory_usage_d18616 => '内存占用';

  @override
  String get payload_is_empty_a347a8 => '内容为空';

  @override
  String get core_abe8de => '内核';

  @override
  String get core_startup_timed_out_check_activit_7fdfe4 =>
      '内核启动超时，请在「监控 → 日志」查看详细错误原因。';

  @override
  String get core_heap_159dcd => '内核堆内存';

  @override
  String get core_log_level_733a5b => '内核日志级别';

  @override
  String get core_output_667d5d => '内核输出';

  @override
  String get inline_domains_always_active_8b8d40 => '内置域名（始终生效）';

  @override
  String get built_in_rules_335793 => '内置规则';

  @override
  String get built_in_rules_off_selection_kept_d62db6 => '内置规则已关闭，已选应用保留';

  @override
  String get built_in_rules_on_8c5325 => '内置规则已开启';

  @override
  String get conflict_policy_6aa19e => '冲突策略';

  @override
  String get conflict_policy_is_set_to_manual_69afdb => '冲突策略为手动选择';

  @override
  String get conflict_per_app_proxy_is_in_allow_l_81c720 =>
      '冲突：当前为「仅代理所选应用」白名单模式，该应用不在白名单中，不会经过 VPN。';

  @override
  String get conflict_this_app_bypasses_the_vpn_v_d94e1d =>
      '冲突：该应用在「分应用代理黑名单」中，会被 VPN 完全绕过，应用分流规则不会生效。';

  @override
  String get destination_62dd85 => '出口动作';

  @override
  String get exit_ip_check_failed_607ae5 => '出口检测失败';

  @override
  String get exit_ip_check_failed_connection_may_f67b53 => '出口检测失败：连接可能未建立';

  @override
  String get share_this_device_7d8958 => '分享当前配置';

  @override
  String get the_share_has_ended_or_was_already_u_04b644 =>
      '分享端已关闭或已被使用，请重新发起分享';

  @override
  String get share_link_6829e9 => '分享链接';

  @override
  String get share_links_b3da2c => '分享链接';

  @override
  String get link_f7c5c2 => '分享链接';

  @override
  String get per_app_proxy_3617fe => '分应用代理';

  @override
  String get per_app_allow_list_mode_has_no_apps_0a47ef =>
      '分应用代理处于白名单模式但未选择任何应用，请先选择应用。';

  @override
  String get routing_94d905 => '分流';

  @override
  String get routing_rules_1176b4 => '分流与规则';

  @override
  String switch_failed_arg0_31cb58(String arg0) {
    return '切换失败：$arg0';
  }

  @override
  String get change_the_filter_or_select_more_app_e2cdd0 => '切换筛选条件或选择更多应用';

  @override
  String get switch_node_3d9ca2 => '切换节点';

  @override
  String snapshot_failed_arg0_b1d90a(String arg0) {
    return '创建快照失败：$arg0';
  }

  @override
  String get delete_7a8c3e => '删除';

  @override
  String delete_arg0_b17ee5(String arg0) {
    return '删除「$arg0」？';
  }

  @override
  String get delete_snapshot_768c35 => '删除此快照';

  @override
  String get delete_custom_rule_set_209c63 => '删除自定义规则集？';

  @override
  String get delete_node_d10ecd => '删除节点';

  @override
  String get delete_this_snapshot_ec1251 => '删除该快照？';

  @override
  String get ongoing_notification_0dc31b => '前台通知';

  @override
  String get add_to_allow_list_save_f2839a => '加入白名单并保存';

  @override
  String get method_de1f05 => '加密方式';

  @override
  String get dynamic_keyword_filter_optional_d49cf1 => '动态关键词筛选（可选）';

  @override
  String get dynamic_color_234e5b => '动态取色';

  @override
  String get status_and_logs_without_keys_or_node_3a31b5 => '包含状态与日志，不含密钥与节点凭据';

  @override
  String get value_0d4e9b => '匹配值';

  @override
  String get protocol_b0da83 => '协议';

  @override
  String get type_31e4b0 => '协议类型';

  @override
  String history_arg0_b7551e(String arg0) {
    return '历史 ($arg0)';
  }

  @override
  String get raw_sing_box_outbound_json_14851f =>
      '原始 sing-box Outbound JSON（可粘贴完整配置或编辑字段）';

  @override
  String get update_available_31cc6f => '发现新版本';

  @override
  String new_version_v_arg0_available_919b02(String arg0) {
    return '发现新版本 v$arg0';
  }

  @override
  String get cancel_029402 => '取消';

  @override
  String get cancel_download_075830 => '取消下载';

  @override
  String get cancel_connection_87feaa => '取消连接';

  @override
  String get only_selected_apps_use_the_proxy_5d25e8 => '只有所选应用经过代理';

  @override
  String get sync_conflict_541ec2 => '同步冲突';

  @override
  String get name_4f8e99 => '名称';

  @override
  String get name_17ba4d => '名称排序';

  @override
  String get name_optional_34306c => '名称（可选）';

  @override
  String name_arg0_0e4fd6(String arg0) {
    return '名称：$arg0\n';
  }

  @override
  String get background_162438 => '后台';

  @override
  String get low_memory_9a3165 => '后台释放';

  @override
  String get release_ui_in_background_3b681c => '后台释放界面进程';

  @override
  String get suffix_d4528a => '后缀';

  @override
  String get launch_1cac54 => '启动';

  @override
  String get snapshots_are_created_at_launch_12_h_78889e =>
      '启动时自动创建快照（12 小时间隔），恢复配置前也会自动保存一份。';

  @override
  String get connect_on_launch_a3e99d => '启动时自动连接';

  @override
  String get launch_455902 => '启动连接';

  @override
  String get enable_binary_rule_set_matching_15e6b3 => '启用二进制规则集匹配';

  @override
  String get enable_subscription_bb4ec5 => '启用订阅';

  @override
  String get brand_accent_bb0311 => '品牌强调色';

  @override
  String get scan_from_routa_home_to_import_d9dc69 => '在 Routa 首页点「扫码」即可导入';

  @override
  String get add_the_routa_tile_in_quick_settings_b3fd8b =>
      '在系统下拉快捷设置中添加 Routa 磁贴，一键连接或断开';

  @override
  String region_arg0_2100eb(String arg0) {
    return '地区 · $arg0';
  }

  @override
  String get regions_02db31 => '地区分组';

  @override
  String get invalid_url_enter_an_http_s_address_5c32eb =>
      '地址无效，请输入 http(s) 地址';

  @override
  String get scene_30372c => '场景';

  @override
  String scenes_arg0_arg1_f1ce1b(String arg0, String arg1) {
    return '场景 ($arg0/$arg1)';
  }

  @override
  String get scene_name_f302ac => '场景名称';

  @override
  String get domain_31bb50 => '域名';

  @override
  String get domain_ip_6a33c4 => '域名与 IP';

  @override
  String get keywords_cannot_contain_spaces_or_ff4c27 =>
      '域名关键词不能包含空格或 / : ? # @';

  @override
  String get invalid_domain_regular_expression_55bb8f => '域名正则表达式无效';

  @override
  String get dns_lookup_failed_check_network_or_d_fed1e7 =>
      '域名解析失败，请检查网络连接或更换 DNS 预设。';

  @override
  String get working_dde1d8 => '处理中…';

  @override
  String get backup_sync_7d97f4 => '备份与同步';

  @override
  String get backups_strip_the_tailscale_auth_key_53e010 =>
      '备份会自动剔除 Tailscale Auth Key 与 WebDAV 密码，只保留在本机。';

  @override
  String get backup_content_is_invalid_or_corrupt_4db39e => '备份内容无效或已损坏';

  @override
  String get backup_file_exceeds_the_size_limit_b1a97a => '备份文件超过大小限制';

  @override
  String invalid_backup_arg0_da7274(String arg0) {
    return '备份解析失败：$arg0';
  }

  @override
  String get note_optional_86142b => '备注（可选）';

  @override
  String get copy_77a3d4 => '复制';

  @override
  String get copy_ip_623850 => '复制 IP';

  @override
  String get copy_51c518 => '复制内容';

  @override
  String get copy_link_efe73a => '复制分享链接';

  @override
  String get copy_server_cdd0d9 => '复制服务器';

  @override
  String get copy_name_3c5cba => '复制节点名称';

  @override
  String get copy_url_f83f1f => '复制订阅链接';

  @override
  String get copy_link_23ece7 => '复制链接';

  @override
  String get appearance_ba689f => '外观';

  @override
  String get appearance_language_298fc3 => '外观与语言';

  @override
  String get failed_ac788a => '失败';

  @override
  String get always_proxy_b3f2ca => '始终代理';

  @override
  String get always_reject_9c6bca => '始终拦截';

  @override
  String get always_direct_efa015 => '始终直连';

  @override
  String get install_1dbf28 => '安装';

  @override
  String get apk_exceeds_size_limit_962d2c => '安装包体积超过上限';

  @override
  String get apk_package_name_does_not_match_c20ba6 => '安装包包名不一致，无法安装';

  @override
  String get apk_file_is_missing_4d1c8c => '安装包文件不存在';

  @override
  String get invalid_or_corrupted_apk_2decd1 => '安装包无效或已损坏';

  @override
  String get apk_checksum_mismatch_e6fbb4 => '安装包校验失败（SHA-256 不一致）';

  @override
  String get apk_signature_does_not_match_this_ap_fc7ea8 => '安装包签名不一致，无法覆盖安装';

  @override
  String get done_d9887a => '完成';

  @override
  String get full_policy_ceabbc => '完整说明';

  @override
  String get the_complete_policy_lives_in_privacy_087693 =>
      '完整隐私说明见项目根目录 PRIVACY.md，会随版本同步更新。';

  @override
  String get live_activity_491de4 => '实时活动';

  @override
  String get live_traffic_title_2f8a1c => '实时流量';

  @override
  String get network_detection_title_7b3d4e => '网络检测';

  @override
  String get memory_info_title_9c1e2d => '内存信息';

  @override
  String get speed_6465b2 => '实时速率';

  @override
  String get password_35f7ff => '密码';

  @override
  String get password_stored_locally_only_2a4b62 => '密码（仅保存在本机）';

  @override
  String get point_at_a_subscription_or_node_qr_c_aea5b4 => '对准订阅二维码或节点分享二维码';

  @override
  String get the_other_device_fetched_the_backup_0d19c8 => '对方已获取备份，等待其确认恢复。';

  @override
  String get import_2b96bb => '导入';

  @override
  String imported_arg0_0b8e4d(String arg0) {
    return '导入 $arg0';
  }

  @override
  String get import_backup_c0012e => '导入备份';

  @override
  String get paste_backup_json_37292c => '导入备份文本';

  @override
  String get import_nodes_config_c8cc1e => '导入节点 / 配置';

  @override
  String get import_736c01 => '导入订阅';

  @override
  String get import_subscription_9644e0 => '导入订阅';

  @override
  String get import_a_subscription_to_switch_line_0c05af => '导入订阅后即可快速切换线路';

  @override
  String get import_a_subscription_to_bind_region_8d3924 =>
      '导入订阅后即可绑定地区分组或具体节点。';

  @override
  String get import_a_subscription_or_create_a_gr_0fab7b => '导入订阅或创建自定义节点组';

  @override
  String get export_5391de => '导出';

  @override
  String get export_backup_1b0b8d => '导出备份';

  @override
  String export_failed_arg0_1d063b(String arg0) {
    return '导出失败：$arg0';
  }

  @override
  String get export_logs_2b7388 => '导出日志';

  @override
  String exported_arg0_cd26e1(String arg0) {
    return '导出时间：$arg0';
  }

  @override
  String get export_diagnostic_logs_6f68bd => '导出诊断日志';

  @override
  String get export_backup_5b5902 => '导出配置';

  @override
  String arg0_nodes_will_be_removed_98e937(String arg0) {
    return '将移除该订阅的 $arg0 个节点。';
  }

  @override
  String get no_update_feed_url_configured_4150c2 => '尚未配置更新源地址';

  @override
  String get lan_qr_transfer_52f9ad => '局域网 · 二维码互传';

  @override
  String get share_over_lan_8cd285 => '局域网分享配置';

  @override
  String get uploaded_to_webdav_3c200c => '已上传到 WebDAV';

  @override
  String get configuration_restored_from_backup_b59ed4 => '已从备份恢复配置';

  @override
  String get running_elevated_bundled_wintun_56ed8c => '已以管理员运行（内置 Wintun）';

  @override
  String get off_82f37d => '已关闭';

  @override
  String disabled_arg0_nodes_6897c5(String arg0) {
    return '已关闭 · $arg0 节点';
  }

  @override
  String get the_last_200_closed_connections_stay_9698e6 =>
      '已关闭的连接会保留最近 200 条，可随时补建分流规则';

  @override
  String get off_built_in_apps_are_not_added_auto_512751 => '已关闭，不会自动加入内置应用';

  @override
  String switched_to_arg0_f51780(String arg0) {
    return '已切换为$arg0';
  }

  @override
  String switched_to_arg0_c1b3ac(String arg0) {
    return '已切换到 $arg0';
  }

  @override
  String get switched_to_this_test_url_ae5b48 => '已切换到该测速地址';

  @override
  String get local_snapshot_created_48c1ce => '已创建本地快照';

  @override
  String get test_url_removed_1e5db9 => '已删除测速地址';

  @override
  String get custom_rule_set_removed_6f3cab => '已删除自定义规则集';

  @override
  String node_arg0_removed_43274a(String arg0) {
    return '已删除节点 $arg0';
  }

  @override
  String get group_deleted_2baea1 => '已删除节点组';

  @override
  String get subscription_removed_337f96 => '已删除订阅';

  @override
  String added_arg0_built_in_apps_a84583(String arg0) {
    return '已加入 $arg0 个内置应用';
  }

  @override
  String all_arg0_installed_built_in_apps_inc_ada648(String arg0) {
    return '已加入本机 $arg0 个内置应用';
  }

  @override
  String get download_cancelled_54dcd4 => '已取消下载';

  @override
  String get already_in_sync_96c86c => '已同步，无需操作';

  @override
  String get on_b305d5 => '已启用';

  @override
  String copied_arg0_lines_2945ef(String arg0) {
    return '已复制 $arg0 条日志';
  }

  @override
  String copied_arg0_f87cbb(String arg0) {
    return '已复制$arg0';
  }

  @override
  String get exit_ip_copied_eb2e6c => '已复制出口 IP';

  @override
  String get subscription_link_copied_670600 => '已复制订阅链接';

  @override
  String get config_copied_c344b5 => '已复制配置';

  @override
  String get link_copied_8953e8 => '已复制链接';

  @override
  String imported_arg0_arg1_arg2_nodes_arg3_a_8ca514(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
    String arg4,
  ) {
    return '已导入「$arg0」· $arg1 · $arg2 个节点$arg3$arg4';
  }

  @override
  String get backup_exported_07a4df => '已导出备份';

  @override
  String get diagnostic_logs_exported_e279d0 => '已导出诊断日志';

  @override
  String exported_arg0_4e2a01(String arg0) {
    return '已导出：$arg0';
  }

  @override
  String added_arg0_to_arg1_502fe6(String arg0, String arg1) {
    return '已将 $arg0 归入「$arg1」';
  }

  @override
  String core_detected_arg0_dbf512(String arg0) {
    return '已找到内核 $arg0';
  }

  @override
  String created_group_arg0_a12e6e(String arg0) {
    return '已新建节点组「$arg0」';
  }

  @override
  String get you_are_up_to_date_e063c4 => '已是最新版本';

  @override
  String get refresh_paused_the_list_is_frozen_15f48b => '已暂停刷新，列表不会自动变化';

  @override
  String updated_arg0_subscriptions_6d5a50(String arg0) {
    return '已更新 $arg0 个订阅';
  }

  @override
  String updated_arg0_arg1_nodes_951851(String arg0, String arg1) {
    return '已更新「$arg0」· $arg1 个节点';
  }

  @override
  String node_arg0_updated_8676cb(String arg0) {
    return '已更新节点 $arg0';
  }

  @override
  String updated_group_arg0_9601e6(String arg0) {
    return '已更新节点组「$arg0」';
  }

  @override
  String added_arg0_arg1_arg2_nodes_arg3_b4d7c1(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  ) {
    return '已添加「$arg0」· $arg1 · $arg2 个节点$arg3';
  }

  @override
  String get test_url_added_and_selected_99c8ff => '已添加并启用测速地址';

  @override
  String node_arg0_added_5c8f2f(String arg0) {
    return '已添加节点 $arg0';
  }

  @override
  String rule_added_arg0_arg1_252f6b(String arg0, String arg1) {
    return '已添加规则：$arg0 → $arg1';
  }

  @override
  String get cleared_manual_apps_built_in_apps_ke_5165d5 => '已清除手动选择，保留内置应用';

  @override
  String get uploaded_local_configuration_to_the_30836b => '已用本地配置覆盖云端';

  @override
  String get cached_bf4c60 => '已缓存';

  @override
  String app_rule_set_arg0_arg1_6b7004(String arg0, String arg1) {
    return '已设置应用分流：$arg0 → $arg1';
  }

  @override
  String get system_installer_launched_tap_reinst_cf44a8 =>
      '已调起系统安装器。如安装界面未出现，可点击下方重新安装。';

  @override
  String get demo_data_loaded_ui_and_routing_prev_c36f6e =>
      '已载入示例数据：仅用于预览界面与分流，节点不可连接';

  @override
  String get expired_03fd90 => '已过期';

  @override
  String get connected_863545 => '已连接';

  @override
  String get connected_for_bee746 => '已连接时长';

  @override
  String get selected_c2fef0 => '已选';

  @override
  String arg0_selected_a7b8fc(String arg0) {
    return '已选 $arg0';
  }

  @override
  String arg0_apps_selected_4fede6(String arg0) {
    return '已选 $arg0 个应用';
  }

  @override
  String exit_set_arg0_dd4c2a(String arg0) {
    return '已选择出口：$arg0';
  }

  @override
  String get app_724710 => '应用';

  @override
  String get app_process_rule_runtime_d7799e => '应用/进程规则（运行时判定）';

  @override
  String get app_rule_9387fa => '应用分流';

  @override
  String get per_app_177110 => '应用分流';

  @override
  String get per_app_routing_4a659c => '应用分流';

  @override
  String get per_app_rule_791e44 => '应用分流';

  @override
  String get package_name_585139 => '应用包名';

  @override
  String get app_total_9f590f => '应用总内存';

  @override
  String get app_updates_e08dff => '应用更新';

  @override
  String get app_process_memory_fa0d39 => '应用进程内存';

  @override
  String failed_to_apply_config_arg0_03e53f(String arg0) {
    return '应用配置失败：$arg0';
  }

  @override
  String get latency_f72801 => '延迟升序';

  @override
  String get lowest_latency_a84bdf => '延迟升序';

  @override
  String get launch_at_startup_23aa43 => '开机自启';

  @override
  String get rules_scenes_and_groups_referencing_7cf482 =>
      '引用了该节点的规则、场景与节点组会自动回退。';

  @override
  String get references_will_fall_back_to_default_b17145 =>
      '引用该组的场景与规则将回退至默认代理。';

  @override
  String get scenes_referencing_it_will_be_unboun_4bfa17 => '引用该规则集的场景将自动解除绑定。';

  @override
  String get add_to_scene_82a7a9 => '归入场景';

  @override
  String get per_app_routing_requires_android_10_b5fa39 =>
      '当前 Android 版本不支持应用分流（需要 Android 10+）';

  @override
  String get per_app_routing_requires_android_10_7b6446 =>
      '当前 Android 版本低于 10，内核无法获取应用归属，应用分流规则不会生效。请升级系统或改用域名 / IP 规则。';

  @override
  String current_v_arg0_tap_to_check_245808(String arg0) {
    return '当前 v$arg0 · 点按检查';
  }

  @override
  String get currently_used_29b40f => '当前使用';

  @override
  String get exit_56f436 => '当前出口';

  @override
  String matches_arg0_nodes_right_now_2f9aed(String arg0) {
    return '当前匹配到 $arg0 个节点';
  }

  @override
  String get in_app_install_is_not_supported_on_t_f03d3a => '当前平台不支持应用内安装';

  @override
  String get high_latency_consider_switching_52281f => '当前延迟偏高 · 建议切换';

  @override
  String remote_arg0_direct_arg1_1e82fd(String arg0, String arg1) {
    return '当前远程：$arg0 · 直连：$arg1';
  }

  @override
  String get current_configuration_will_be_replac_70e61c => '当前配置将被覆盖。';

  @override
  String get setup_07762e => '待配置';

  @override
  String get quick_rule_b3a2a1 => '快捷分流';

  @override
  String get quick_settings_tile_cb1c96 => '快捷设置磁贴';

  @override
  String get dismiss_ee052c => '忽略';

  @override
  String get restore_649524 => '恢复';

  @override
  String get a_local_snapshot_is_saved_before_res_b96e40 => '恢复云端前会自动保存一份本地快照。';

  @override
  String get restore_backup_0b7086 => '恢复备份？';

  @override
  String get restore_lan_backup_160421 => '恢复局域网的备份？';

  @override
  String get restore_snapshot_c8eecd => '恢复此快照';

  @override
  String get restore_this_snapshot_ccd303 => '恢复此本地快照？';

  @override
  String get or_paste_the_share_link_981cfc => '或粘贴分享链接';

  @override
  String get resolve_all_domains_through_remote_d_fce8f2 =>
      '所有域名均经远程 DNS 解析，不使用直连 DNS 解析 .cn / 国内域名';

  @override
  String get every_app_follows_the_routing_rules_7f5c9e => '所有应用遵循当前分流规则';

  @override
  String get selected_apps_skip_the_proxy_1c672e => '所选应用不经过代理';

  @override
  String get add_node_manually_a7d8f6 => '手动添加节点';

  @override
  String get restore_by_pasting_json_manually_36a535 => '手动粘贴 JSON 内容恢复';

  @override
  String get manual_nodes_6fa609 => '手动节点';

  @override
  String get manual_selector_054157 => '手动选择 (Selector)';

  @override
  String get open_release_page_f3b68c => '打开发布页';

  @override
  String get connect_automatically_when_the_app_o_4ef19f => '打开应用后自动建立连接';

  @override
  String get extended_network_tailscale_91df20 => '扩展网络 · Tailscale';

  @override
  String get scan_qr_code_d1f5f2 => '扫描二维码';

  @override
  String get qr_scan_c8f4b9 => '扫码';

  @override
  String get share_node_9006dd => '扫码分享节点';

  @override
  String get scan_qr_d88d71 => '扫码导入';

  @override
  String get scan_to_import_5cc38b => '扫码导入';

  @override
  String get qr_scanning_is_android_only_for_now_f0108a => '扫码导入当前仅支持 Android';

  @override
  String get fetch_settings_optional_a3c5f7 => '抓取设置（可选）';

  @override
  String get reject_a0c538 => '拦截';

  @override
  String get specific_node_21ea45 => '指定节点';

  @override
  String specific_node_arg0_bcd62f(String arg0) {
    return '指定节点 ($arg0)';
  }

  @override
  String get include_regions_dynamically_2dcc6a => '按地区自动纳入';

  @override
  String per_app_rule_arg0_be2b52(String arg0) {
    return '按应用分流：$arg0…';
  }

  @override
  String get sort_baa3d0 => '排序方式';

  @override
  String get accept_routes_b1dc0f => '接受子网路由';

  @override
  String get accept_subnet_routes_advertised_by_t_58c387 => '接受尾网其他节点广播的子网路由';

  @override
  String get notes_099295 => '提示';

  @override
  String get search_installed_app_or_package_58beb1 => '搜索已安装应用或包名';

  @override
  String get search_apps_6039dc => '搜索应用';

  @override
  String get search_logs_318d0b => '搜索日志';

  @override
  String get search_nodes_regions_groups_83e2e9 => '搜索节点 / 地区 / 节点组';

  @override
  String get search_node_server_protocol_559633 => '搜索节点名称 / 服务器 / 协议';

  @override
  String get search_subscriptions_groups_nodes_eecbc5 => '搜索订阅 / 节点组 / 节点';

  @override
  String get base64_sing_box_clash_provider_vless_0e3edf =>
      '支持 Base64 · sing-box · Clash · Provider · VLESS · TUIC 等';

  @override
  String get any_remote_binary_srs_rule_set_it_wi_fba32f =>
      '支持任意远程二进制 .srs 规则集，添加后自动下载并可绑定到场景。';

  @override
  String get failover_fallback_8af2dc => '故障转移 (Fallback)';

  @override
  String get data_updates_33d8ba => '数据与更新';

  @override
  String get file_858dbb => '文件';

  @override
  String get the_selected_file_is_empty_23576a => '文件内容为空';

  @override
  String get backup_files_52a0a3 => '文件备份';

  @override
  String get close_d3c4e4 => '断开';

  @override
  String get disconnecting_539b35 => '断开中…';

  @override
  String get stopping_19f98f => '断开中…';

  @override
  String get close_all_32d073 => '断开全部';

  @override
  String get disconnect_58cb3b => '断开连接';

  @override
  String get new_1b7a56 => '新建';

  @override
  String get new_scene_f0d5e0 => '新建场景卡片';

  @override
  String get new_scene_card_266840 => '新建场景卡片';

  @override
  String get new_app_rule_d74fa5 => '新建应用分流';

  @override
  String get new_custom_node_group_3449ef => '新建自定义节点组';

  @override
  String get new_rule_1b0ced => '新建自定义规则';

  @override
  String get new_group_517627 => '新建节点组';

  @override
  String get no_matching_history_f2110f => '无匹配历史';

  @override
  String get no_matching_nodes_517f49 => '无匹配节点';

  @override
  String get no_matches_2fdc89 => '无匹配连接';

  @override
  String get unable_to_open_camera_check_camera_p_6f98db => '无法打开相机，请检查相机权限';

  @override
  String get unable_to_open_system_vpn_settings_a4fa6c => '无法打开系统 VPN 设置';

  @override
  String get app_storage_is_unavailable_3f4f15 => '无法访问应用存储目录';

  @override
  String get could_not_launch_the_system_installe_68cd72 => '无法调起系统安装器';

  @override
  String get no_account_no_telemetry_no_ads_b23199 => '无账号 · 无遥测 · 无广告';

  @override
  String get no_telemetry_local_only_data_permiss_769d76 =>
      '无遥测 · 数据仅保存在本机 · 权限用途';

  @override
  String get no_telemetry_stored_on_your_device_730dd8 => '无遥测 · 配置仅保存在本机';

  @override
  String logs_arg0_d726dd(String arg0) {
    return '日志 ($arg0)';
  }

  @override
  String get newest_wins_87bb58 => '时间戳优先';

  @override
  String get show_routa_3e4c96 => '显示主窗口';

  @override
  String get show_ip_526b27 => '显示完整 IP';

  @override
  String show_more_arg0_left_e9ba35(String arg0) {
    return '显示更多（剩余 $arg0 个）';
  }

  @override
  String get show_system_apps_10143a => '显示系统应用';

  @override
  String get smart_sync_3424a9 => '智能同步';

  @override
  String get pause_298b17 => '暂停刷新';

  @override
  String get no_matching_nodes_82d315 => '暂无匹配节点，点击右上角编辑添加';

  @override
  String get no_connection_history_1ca47c => '暂无历史连接';

  @override
  String get no_nodes_yet_b3a39c => '暂无可切换节点';

  @override
  String get no_logs_a7a14b => '暂无日志';

  @override
  String get no_release_notes_provided_d7b40a => '暂无更新说明';

  @override
  String get no_local_snapshots_yet_c90aaa => '暂无本地快照';

  @override
  String get no_connections_405d1f => '暂无活跃连接';

  @override
  String get no_custom_rules_4f8bee => '暂无自定义规则';

  @override
  String get no_subscriptions_f47d03 => '暂无订阅';

  @override
  String get more_596bbd => '更多';

  @override
  String get update_7b0944 => '更新';

  @override
  String get updates_about_f96fc3 => '更新与关于';

  @override
  String get update_all_subscriptions_a37e3b => '更新全部订阅';

  @override
  String update_failed_arg0_c53be5(String arg0) {
    return '更新失败：$arg0';
  }

  @override
  String get update_failed_no_supported_nodes_18e4a8 => '更新失败：订阅中没有可用节点';

  @override
  String updated_arg0_failed_arg1_b7d60b(String arg0, String arg1) {
    return '更新完成：成功 $arg0，失败 $arg1';
  }

  @override
  String get update_feed_response_too_large_d75862 => '更新源响应过大';

  @override
  String get update_feed_url_16d122 => '更新源地址';

  @override
  String get invalid_update_feed_url_2ee9f2 => '更新源地址无效';

  @override
  String get update_feed_has_no_version_5844a4 => '更新源缺少版本信息';

  @override
  String update_feed_returned_http_arg0_33f555(String arg0) {
    return '更新源返回 HTTP $arg0';
  }

  @override
  String get update_feed_response_is_invalid_4aaedf => '更新源返回的内容无法解析';

  @override
  String get update_b10f3f => '更新订阅';

  @override
  String get what_s_new_b04d28 => '更新说明';

  @override
  String new_v_arg0_21c342(String arg0) {
    return '有新版本 v$arg0';
  }

  @override
  String get server_08d0e9 => '服务器';

  @override
  String get server_8021ae => '服务器地址';

  @override
  String server_returned_http_arg0_320c42(String arg0) {
    return '服务器返回 HTTP $arg0';
  }

  @override
  String get routa_core_exe_not_found_72720c => '未找到内核 routa-core.exe';

  @override
  String get core_binary_routa_core_exe_not_found_1ff912 =>
      '未找到内核文件 routa-core.exe，请检查安装目录或 ROUTA_CORE_PATH。';

  @override
  String get vpn_permission_denied_please_approve_06fa2b =>
      '未授予 VPN 权限，请在系统弹窗中点击「确定」允许连接。';

  @override
  String get elevation_cancelled_tun_stays_off_8730ed => '未授予管理员权限，已保持关闭';

  @override
  String get no_installed_built_in_apps_found_a30bd1 => '未检测到已安装的内置应用';

  @override
  String get no_subscription_3e830d => '未添加订阅';

  @override
  String get unknown_be6df2 => '未知格式';

  @override
  String get remote_a0867d => '未缓存';

  @override
  String get not_set_e6d99b => '未设置';

  @override
  String get not_set_switch_logs_level_to_info_to_94a1a1 =>
      '未设置（首次连接需切换日志级别为 Info 查看登录链接）';

  @override
  String get disconnected_2bdc29 => '未连接';

  @override
  String get idle_115ad3 => '未连接';

  @override
  String get not_configured_0ece3a => '未配置';

  @override
  String get what_to_do_when_local_and_remote_dif_37a212 => '本地与云端不一致时如何处理';

  @override
  String get local_first_no_usage_data_is_sent_by_335130 => '本地优先，默认不发送任何使用数据。';

  @override
  String get local_address_3fbb2d => '本地地址 (Address)';

  @override
  String get locally_imported_subscriptions_canno_a2de45 => '本地导入的订阅无法在线更新';

  @override
  String get this_device_78bcaf => '本地当前配置';

  @override
  String get local_58cd7c => '本地快照';

  @override
  String get local_backup_is_newer_uploaded_to_th_318ce6 => '本地更新，已上传覆盖云端';

  @override
  String get local_ports_core_4df8a0 => '本地端口与内核';

  @override
  String get local_port_is_already_in_use_change_dd1d3a =>
      '本地端口已被占用，请在「设置 → 混合端口 / Clash API 端口」更换端口后重试。';

  @override
  String get local_snapshots_db9ca3 => '本地自动备份';

  @override
  String arg0_installed_arg1_selected_7dc111(String arg0, String arg1) {
    return '本机已安装 $arg0 个内置应用，已选 $arg1 个';
  }

  @override
  String get session_383bf7 => '本次流量';

  @override
  String get permissions_serve_specific_features_a26a69 => '权限只用于对应功能';

  @override
  String source_arg0_63e125(String arg0) {
    return '来源：$arg0\n';
  }

  @override
  String get active_connections_history_and_live_ddb161 => '查看活跃连接、连接历史与运行日志';

  @override
  String get view_config_b01c77 => '查看配置';

  @override
  String get validation_failed_4c3da0 => '校验失败';

  @override
  String get failed_to_verify_apk_463c26 => '校验安装包时出错';

  @override
  String get validation_passed_17ae06 => '校验通过';

  @override
  String get validate_config_9fad49 => '校验配置';

  @override
  String get invalid_dns_use_https_tls_quic_udp_t_7af525 =>
      '格式无效：使用 https:// / tls:// / quic:// / udp:// / tcp:// / 纯 IP（可带端口）或 system';

  @override
  String get check_for_updates_e34a4a => '检查更新';

  @override
  String get update_check_timed_out_695fde => '检查更新超时';

  @override
  String get check_whether_the_generated_config_i_a2af8a =>
      '检查生成的 sing-box 配置是否可用';

  @override
  String get test_5da0ed => '检测';

  @override
  String get check_core_dns_connectivity_exit_ip_9cb18a =>
      '检测内核、DNS、连通性、出口 IP 与当前节点延迟';

  @override
  String get detect_exit_ip_b5fde7 => '检测出口 IP';

  @override
  String get checking_exit_ip_7e3f1a => '正在检测出口 IP…';

  @override
  String get clipboard_subscription_detected_301293 => '检测到剪贴板订阅 / 节点';

  @override
  String get mode_980649 => '模式';

  @override
  String get regex_4f18ab => '正则';

  @override
  String get downloading_ada843 => '正在下载…';

  @override
  String get matching_installed_apps_98aaf4 => '正在匹配已安装应用…';

  @override
  String get establishing_tunnel_tap_to_cancel_887ba2 => '正在建立连接，轻触可取消';

  @override
  String get disconnecting_ff2ad0 => '正在断开…';

  @override
  String get closing_tunnel_8ad463 => '正在断开连接…';

  @override
  String get verifying_package_eea0ec => '正在校验安装包…';

  @override
  String get checking_0ce063 => '正在检查…';

  @override
  String get checking_core_dns_connectivity_and_a_158edb =>
      '正在检测内核、DNS、连通性与当前节点…';

  @override
  String get connecting_765ae9 => '正在连接…';

  @override
  String get node_hostname_in_tailnet_c2a24f => '此设备在尾网中的名称';

  @override
  String get every_12_h_2430f3 => '每 12 小时';

  @override
  String get every_24_h_9410bf => '每 24 小时';

  @override
  String get at_most_once_per_24_h_requires_a_fee_8f4349 =>
      '每 24 小时最多一次，需先配置更新源';

  @override
  String get every_3_days_6952a0 => '每 3 天';

  @override
  String get every_6_h_ab7a38 => '每 6 小时';

  @override
  String every_arg0_h_128e9c(String arg0) {
    return '每 $arg0 小时';
  }

  @override
  String get ask_me_c43ee0 => '每次询问';

  @override
  String get no_matching_apps_b81def => '没有匹配的应用';

  @override
  String get no_matching_node_or_group_a11519 => '没有匹配的节点或节点组';

  @override
  String get no_apps_to_show_60b12c => '没有可显示的应用';

  @override
  String get no_remote_subscriptions_to_update_7d8fbf => '没有可更新的远程订阅';

  @override
  String get activity_logs_324fb4 => '活动与日志';

  @override
  String active_arg0_d1eafd(String arg0) {
    return '活跃 ($arg0)';
  }

  @override
  String get connections_eb1cec => '活跃连接';

  @override
  String get light_4bc350 => '浅色';

  @override
  String get test_9ef8ea => '测延迟';

  @override
  String get test_delay_0289c8 => '测延迟';

  @override
  String get test_all_node_latencies_c40388 => '测试全部节点延迟';

  @override
  String get test_88e146 => '测试连接';

  @override
  String get ping_23b7f3 => '测速';

  @override
  String get testing_9f705e => '测速中…';

  @override
  String get test_all_527b74 => '测速全部';

  @override
  String get latency_test_urls_585712 => '测速地址';

  @override
  String get test_urls_666aa2 => '测速地址';

  @override
  String get test_auto_select_dns_71ab89 => '测速并自动选择';

  @override
  String get measure_tcp_latency_of_presets_and_p_349224 =>
      '测量预设 DNS 的 TCP 延迟并选择最快；自定义配置保持不变';

  @override
  String get dark_be475f => '深色';

  @override
  String get mixed_port_14ba2a => '混合端口';

  @override
  String get add_22e278 => '添加';

  @override
  String get add_url_0f7933 => '添加地址';

  @override
  String get add_download_c34429 => '添加并下载';

  @override
  String get add_test_url_116771 => '添加测速地址';

  @override
  String get add_custom_srs_f02afd => '添加自定义 .srs';

  @override
  String get add_custom_rule_set_8608f1 => '添加自定义规则集';

  @override
  String get add_node_d81739 => '添加节点';

  @override
  String get add_rule_f4d381 => '添加规则';

  @override
  String get rule_match_conditions_3f8a1c => '匹配条件';

  @override
  String get rule_add_condition_7c2d4e => '添加条件';

  @override
  String get rule_remove_condition_9b1e6f => '删除条件';

  @override
  String get rule_condition_logic_hint_4d8a2b => '不同条件类型需同时满足；同一类型多个值任一满足';

  @override
  String get rule_at_least_one_condition_6f3c9d => '至少填写一个匹配条件';

  @override
  String get rule_legacy_port_condition_2e7b5a => '端口（旧规则兼容）';

  @override
  String get choose_subscription_or_group_8a4f1c => '选择订阅或节点组';

  @override
  String get subscriptions_section_5c2d9e => '订阅';

  @override
  String get search_subscription_or_group_9d3e1a => '搜索订阅 / 节点组';

  @override
  String get add_subscription_6c35d6 => '添加订阅';

  @override
  String get clear_ded32a => '清空';

  @override
  String get clear_history_04877b => '清空历史';

  @override
  String get clear_ee45e4 => '清除';

  @override
  String get clear_f6a352 => '清除选择';

  @override
  String get change_c6d2f0 => '点击更换';

  @override
  String get tap_to_choose_a_node_0f5385 => '点击选择线路';

  @override
  String get config_validation_failed_open_settin_2e02af =>
      '生成的配置未通过内核校验，请点击「设置 → 校验当前配置」查看细节。';

  @override
  String get use_remote_8bdcbd => '用云端恢复';

  @override
  String get on_the_other_device_use_backup_sync_2514ab =>
      '用另一台设备在「备份与同步 → 从另一台设备导入」扫码或粘贴下面的链接：';

  @override
  String get username_5cc1ad => '用户名';

  @override
  String get username_optional_7f6a02 => '用户名（可留空）';

  @override
  String get keep_local_78e4fd => '用本地覆盖云端';

  @override
  String get core_picks_the_lowest_latency_node_0732fc => '由内核自动选择延迟最低的节点';

  @override
  String get interface_automation_62d515 => '界面与自动化';

  @override
  String get language_a5760f => '界面语言';

  @override
  String get auto_detect_when_empty_58fbb7 => '留空则自动尝试常见客户端';

  @override
  String get start_minimized_in_tray_on_login_d4e718 => '登录 Windows 后静默驻留托盘';

  @override
  String get reject_the_connection_edff56 => '直接拒绝连接';

  @override
  String get direct_70d485 => '直连';

  @override
  String get direct_dns_0c3215 => '直连 DNS';

  @override
  String direct_dns_arg0_arg1_ms_b4c4ea(String arg0, String arg1) {
    return '直连 DNS：$arg0 $arg1 ms';
  }

  @override
  String get direct_d8d734 => '直连模式';

  @override
  String get direct_mode_350877 => '直连模式';

  @override
  String get an_identical_rule_already_exists_dd2c68 => '相同规则已存在';

  @override
  String get ok_f3ed8c => '确定';

  @override
  String get confirm_c9299f => '确认';

  @override
  String get demo_5276ee => '示例数据';

  @override
  String get demo_data_6a3ff2 => '示例数据';

  @override
  String get demo_nodes_offline_e3ba1c => '示例节点（离线）';

  @override
  String get demo_subscription_already_exists_b3bf4c => '示例订阅已存在';

  @override
  String get prevent_apps_from_bypassing_the_vpn_46d686 =>
      '禁止应用绕过 VPN（strict_route）';

  @override
  String get private_key_685729 => '私钥 (Private Key)';

  @override
  String get remove_from_bypass_save_4ec2d4 => '移出黑名单并保存';

  @override
  String get later_71deea => '稍后';

  @override
  String get snapshot_now_a2fbd8 => '立即备份';

  @override
  String get port_9c2863 => '端口';

  @override
  String get port_23272b => '端口';

  @override
  String port_arg0_arg1_0e2691(String arg0, String arg1) {
    return '端口 ($arg0–$arg1)';
  }

  @override
  String get port_must_be_443_or_8000_9000_0b3dbe => '端口格式应为 443 或 8000:9000';

  @override
  String get port_must_be_1_65535_2dafd9 => '端口范围为 1–65535';

  @override
  String get waiting_link_is_valid_for_5_minutes_9a8a47 =>
      '等待连接… 链接 5 分钟内有效且只能使用一次。';

  @override
  String get filter_host_rule_node_3548b4 => '筛选域名 / 规则 / 节点';

  @override
  String get filter_nodes_or_subscription_5311ca => '筛选节点或订阅名';

  @override
  String get manage_all_nodes_subscriptions_629c6f => '管理全部节点与订阅';

  @override
  String get type_645adb => '类型';

  @override
  String get paste_3ac5c3 => '粘贴';

  @override
  String get paste_file_9f4016 => '粘贴 / 文件';

  @override
  String get paste_json_backup_8b8ff1 => '粘贴 JSON 备份…';

  @override
  String get paste_a_previously_exported_json_bac_07d022 =>
      '粘贴之前导出的 JSON 备份内容；恢复前会自动保存当前快照。';

  @override
  String get paste_backup_json_f8a9b4 => '粘贴备份文本';

  @override
  String get system_vpn_settings_c75427 => '系统 VPN 设置';

  @override
  String get system_proxy_794ba6 => '系统代理';

  @override
  String get system_shortcuts_ded496 => '系统快捷入口';

  @override
  String get proxies_05d7a6 => '线路';

  @override
  String arg0_bypassed_dc32e5(String arg0) {
    return '绕过 $arg0 个应用';
  }

  @override
  String get bypass_selected_apps_5d5446 => '绕过所选应用';

  @override
  String get resume_26df87 => '继续刷新';

  @override
  String get edit_bfb34d => '编辑';

  @override
  String get edit_name_url_cf042f => '编辑名称与链接';

  @override
  String get edit_scene_card_26a1f3 => '编辑场景卡片';

  @override
  String get edit_node_6b35b5 => '编辑节点';

  @override
  String get edit_group_57d305 => '编辑节点组';

  @override
  String get edit_node_group_809808 => '编辑节点组';

  @override
  String get group_kind_section_5a1c7e => '节点组类型';

  @override
  String get group_kind_selector_desc_2b4d6f => '按所选节点顺序排列，可手动控制使用哪一个。';

  @override
  String get group_kind_urltest_desc_7e9a1c => '自动测试成员节点延迟并选择最低延迟的节点。';

  @override
  String get group_kind_fallback_desc_4c6f8b => '优先使用排在前面的节点，不可用时按顺序故障转移。';

  @override
  String get group_dynamic_section_3f8d2a => '动态成员';

  @override
  String get group_dynamic_hint_9c4e1b => '关键词或地区会自动纳入匹配节点，并与手动勾选的节点合并。';

  @override
  String get group_pick_nodes_hint_6a2d7c => '点按节点切换勾选；搜索只筛选当前列表，不会取消已选节点。';

  @override
  String get select_all_1c7e9a => '全选';

  @override
  String get edit_rule_8fc6c7 => '编辑规则';

  @override
  String get edit_subscription_f6de46 => '编辑订阅';

  @override
  String get missing_a22b4f => '缺失';

  @override
  String get missing_server_acbe43 => '缺少 server';

  @override
  String get network_check_58441d => '网络自检';

  @override
  String get network_error_cannot_reach_the_serve_839436 => '网络错误，无法连接到服务器';

  @override
  String network_error_arg0_2fa645(String arg0) {
    return '网络错误：$arg0';
  }

  @override
  String get auto_214d40 => '规则';

  @override
  String get auto_select_ee3d97 => '自动优选';

  @override
  String get auto_select_urltest_533009 => '自动优选 (URLTest)';

  @override
  String get automation_8d960c => '启动与省电';

  @override
  String get power_saver_section_5e2a1c => '省电';

  @override
  String get power_saver_title_3a9c1d => '一键省电';

  @override
  String get power_saver_subtitle_8f4b2e =>
      '开启后暂停后台实时监控与自动刷新、降低轮询频率；Android 已连接时退到后台还会释放界面进程以省内存。不会断开连接或降低代理速度，重进 App 会重新加载界面';

  @override
  String get power_saver_active_6d1e7f => '省电中';

  @override
  String get auto_check_for_updates_9f2fd1 => '自动检查更新';

  @override
  String get auto_mode_c9bc16 => '自动模式';

  @override
  String get auto_select_f70f0b => '自动选择';

  @override
  String get auto_rule_5507cc => '自动（规则）';

  @override
  String get custom_2fc91a => '自定义';

  @override
  String get custom_direct_dns_1ae883 => '自定义直连 DNS';

  @override
  String get custom_groups_c8726a => '自定义节点组';

  @override
  String get custom_rule_0ae27e => '自定义规则';

  @override
  String custom_rules_arg0_arg1_0e3ac8(String arg0, String arg1) {
    return '自定义规则 ($arg0/$arg1)';
  }

  @override
  String get custom_remote_dns_463dd0 => '自定义远程 DNS';

  @override
  String get node_b85017 => '节点名称';

  @override
  String get node_name_311d55 => '节点名称';

  @override
  String get name_2ca1a7 => '节点名称';

  @override
  String get group_d22ea7 => '节点组';

  @override
  String get groups_c1a323 => '节点组';

  @override
  String group_arg0_0c7098(String arg0) {
    return '节点组 · $arg0';
  }

  @override
  String get group_name_e20c6a => '节点组名称';

  @override
  String nodes_arg0_matches_85cc1c(String arg0) {
    return '节点（匹配 $arg0 个）';
  }

  @override
  String get nodes_top_12_by_latency_search_for_a_969d99 =>
      '节点（延迟最低前 12 个，可搜索全部）';

  @override
  String range_arg0_arg1_d221b6(String arg0, String arg1) {
    return '范围 $arg0–$arg1';
  }

  @override
  String get form_ae37a4 => '表单模式';

  @override
  String get rule_sets_srs_4698e1 => '规则集 (.srs)';

  @override
  String get rule_sets_srs_bba75a => '规则集 (.srs) 绑定';

  @override
  String rule_sets_arg0_arg1_d10bae(String arg0, String arg1) {
    return '规则集 ($arg0/$arg1)';
  }

  @override
  String rule_sets_updated_arg0_7923fb(String arg0) {
    return '规则集更新完成：$arg0 个';
  }

  @override
  String rule_sets_updated_arg0_ok_arg1_faile_85372b(String arg0, String arg1) {
    return '规则集更新完成：成功 $arg0，失败 $arg1';
  }

  @override
  String get rule_sets_are_already_updating_97c7ed => '规则集正在更新中…';

  @override
  String get subscriptions_nodes_rules_snapshots_f9baa7 =>
      '订阅、节点、规则、快照与日志保存在本机。卸载应用或清除数据后即被删除；WebDAV 密码与 Tailscale Auth Key 会从备份中剔除。';

  @override
  String download_failed_arg0_e74afd(String arg0) {
    return '订阅下载失败：$arg0';
  }

  @override
  String get subscription_and_rule_set_downloads_af1394 =>
      '订阅与规则集下载、应用更新源、WebDAV 同步、局域网互传、出口 IP 检测（ip-api.com）、DNS 测速、代理节点与 Tailscale 控制面。Routa 没有自有后端服务器。';

  @override
  String import_failed_arg0_7ac73f(String arg0) {
    return '订阅导入失败：$arg0';
  }

  @override
  String get subscription_auto_update_7eb2f3 => '订阅自动更新';

  @override
  String get subscription_url_c4aac8 => '订阅链接';

  @override
  String get url_a78d26 => '订阅链接';

  @override
  String get use_f37df1 => '设为出口';

  @override
  String get set_as_exit_035582 => '设为当前出口';

  @override
  String get settings_175f87 => '设置';

  @override
  String get diagnostics_core_6fcc6a => '诊断与内核';

  @override
  String get diagnostic_tools_d6a652 => '诊断工具';

  @override
  String domain_already_exists_in_arg0_6f70eb(String arg0) {
    return '该域名已在场景「$arg0」中';
  }

  @override
  String get this_feed_provides_no_download_link_8c50ad => '该更新源未提供下载地址';

  @override
  String get no_rules_match_this_filter_f3d6a9 => '该筛选下暂无规则';

  @override
  String get this_connection_has_no_domain_or_ip_24f598 => '该连接没有可用的域名或 IP';

  @override
  String get language_b91d33 => '语言';

  @override
  String get import_and_enable_a_subscription_fir_06937e => '请先导入并启用订阅';

  @override
  String get connect_first_to_test_latency_e6ba09 => '请先连接后再测速';

  @override
  String get configure_a_webdav_url_first_f4a1ae => '请先配置 WebDAV 地址';

  @override
  String get allow_routa_to_install_unknown_apps_093a6a =>
      '请在系统设置中允许 Routa 安装未知应用，然后返回点击「重新安装」。';

  @override
  String get value_is_required_dbf8c3 => '请填写匹配内容';

  @override
  String get please_enter_a_scene_name_7468b4 => '请填写场景名称';

  @override
  String get enter_a_valid_server_and_port_45b1d2 => '请填写有效的服务器与端口';

  @override
  String header_line_arg0_must_be_key_value_573757(String arg0) {
    return '请求头第 $arg0 行格式应为 Key: Value';
  }

  @override
  String get headers_key_value_per_line_c1ee20 => '请求头（每行 Key: Value）';

  @override
  String get enter_a_dns_address_28a100 => '请输入 DNS 地址';

  @override
  String get enter_the_share_link_d78bf0 => '请输入分享链接';

  @override
  String get enter_a_valid_ip_cidr_e_g_10_0_0_0_8_d42d2f =>
      '请输入有效 IP/CIDR，如 10.0.0.0/8 或 1.1.1.1/32';

  @override
  String get enter_a_valid_domain_suffix_e_g_open_9e9152 =>
      '请输入有效域名后缀，如 openai.com';

  @override
  String get enter_a_valid_domain_or_ip_2ad9db => '请输入有效域名或 IP';

  @override
  String get enter_a_valid_domain_e_g_api_example_d6dadf =>
      '请输入有效域名，如 api.example.com';

  @override
  String get enter_a_valid_package_name_e_g_com_e_bce0e7 =>
      '请输入有效应用包名，如 com.example.app';

  @override
  String get enter_a_valid_http_s_srs_url_b1a57e => '请输入有效的 http(s) .srs 链接';

  @override
  String get enter_a_valid_http_s_url_38cf78 => '请输入有效的 http(s) 地址';

  @override
  String get enter_a_valid_http_s_rule_set_url_19d391 => '请输入有效的 http(s) 规则集链接';

  @override
  String get enter_a_valid_http_s_subscription_ur_c091d6 =>
      '请输入有效的 http(s) 订阅链接';

  @override
  String get to_333f36 => '超时';

  @override
  String get timeout_6b9cb8 => '超时';

  @override
  String get system_aa847a => '跟随系统';

  @override
  String get match_your_wallpaper_and_system_colo_d31c18 => '跟随系统壁纸与主题色';

  @override
  String get follow_the_currently_selected_node_a_c26615 => '跟随首页当前选择的节点或自动优选';

  @override
  String get insecure_021c57 => '跳过校验';

  @override
  String get tap_the_button_to_connect_79cc05 => '轻触按钮开启连接';

  @override
  String get inspect_domain_or_ip_0c18c2 => '输入域名或 IP 检测分流';

  @override
  String get enter_a_custom_dns_server_96236a => '输入自定义 DNS 服务器';

  @override
  String get no_inline_domains_yet_add_a_domain_o_5f1278 =>
      '还没有内置域名，可添加域名或 IP。';

  @override
  String get process_e14613 => '进程';

  @override
  String get process_name_f51db5 => '进程名';

  @override
  String get process_name_cannot_contain_spaces_d44ea4 => '进程名不能包含空格';

  @override
  String get remote_dns_be9286 => '远程 DNS';

  @override
  String remote_dns_arg0_arg1_ms_168532(String arg0, String arg1) {
    return '远程 DNS：$arg0 $arg1 ms';
  }

  @override
  String get full_url_of_the_remote_backup_file_fe82d1 => '远端备份文件的完整地址';

  @override
  String get remote_file_url_876581 => '远端文件地址';

  @override
  String get remote_folder_is_missing_create_it_o_97e118 =>
      '远端目录不存在，请先在 WebDAV 服务器上创建目录';

  @override
  String get connect_5752f8 => '连接';

  @override
  String get connection_network_a55131 => '连接与网络';

  @override
  String get connecting_56d14c => '连接中…';

  @override
  String get connect_to_test_latency_ddd8d4 => '连接后可测速';

  @override
  String get connect_first_to_switch_this_group_7ef4fb => '连接后才能切换该分组';

  @override
  String get connect_first_to_test_latency_2a9c04 => '连接后才能测速';

  @override
  String get connection_error_82d608 => '连接失败';

  @override
  String get reach_tailnet_devices_accept_routes_d6abb6 =>
      '连接尾网设备 / 接受子网路由 / 使用 Exit Node';

  @override
  String get error_f24e19 => '连接异常';

  @override
  String get while_connected_exit_the_ui_process_89f7ce =>
      '连接时切到后台约 2 秒后退出界面进程，仅保留 VPN 内核；重新打开需冷启动';

  @override
  String get connection_timed_out_d39519 => '连接超时，请检查网络或服务器地址';

  @override
  String get quit_routa_ea36e2 => '退出 Routa';

  @override
  String get choose_one_for_latency_tests_b35245 => '选择一个用于节点延迟测试';

  @override
  String get choose_a_mode_above_to_pick_apps_you_1fece2 =>
      '选择一种分流模式后，可在下方挑选应用；已选列表会一直保留。';

  @override
  String get destination_cabf82 => '选择出口';

  @override
  String get select_backup_7c4f23 => '选择备份文件';

  @override
  String get choose_node_group_043119 => '选择指定节点 / 节点组…';

  @override
  String get select_file_6c9680 => '选择文件';

  @override
  String get notifications_shortcuts_579b76 => '通知与快捷方式';

  @override
  String get live_speed_in_notification_4f4bb3 => '通知栏实时速率';

  @override
  String get show_node_name_in_notification_ae13dd => '通知栏显示节点名称';

  @override
  String get your_data_stays_on_your_device_843ee3 => '配置与数据仅保存在本机';

  @override
  String get config_validation_eaa176 => '配置校验';

  @override
  String get config_preview_1fc4dc => '配置预览';

  @override
  String get reinstall_262dda => '重新安装';

  @override
  String get run_again_9a8478 => '重新检测';

  @override
  String get re_detect_core_db1c31 => '重新检测内核';

  @override
  String get retry_303964 => '重试';

  @override
  String get retry_download_1a69da => '重试下载';

  @override
  String get invalid_link_279ee2 => '链接格式无效';

  @override
  String get no_expiry_b8cc0a => '长期有效';

  @override
  String get flashlight_639cac => '闪光灯';

  @override
  String get extra_optional_ecd6bf => '附加参数（可选）';

  @override
  String get privacy_8b8a68 => '隐私说明';

  @override
  String get privacy_policy_09b498 => '隐私说明';

  @override
  String get hide_ip_c3aeae => '隐藏完整 IP';

  @override
  String get administrator_required_a9aea5 => '需要管理员权限';

  @override
  String get requires_admin_prompts_to_restart_62d618 => '需要管理员权限，开启后将提示重启';

  @override
  String get preview_the_generated_sing_box_json_a0fb8e =>
      '预览当前生成的 sing-box JSON';

  @override
  String get show_activity_logs_on_home_a8103a => '首页显示活动与日志入口';

  @override
  String get advanced_5fce65 => '高级';

  @override
  String get advanced_connection_1bc5cc => '高级连接';

  @override
  String get default_proxy_936134 => '默认代理';

  @override
  String get official_control_plane_default_adf6ed => '默认官方控制面';

  @override
  String get default_894fc0 => '默认排序';

  @override
  String get system_hostname_962464 => '默认设备名';

  @override
  String get default_order_6bb479 => '默认顺序';

  @override
  String arg0_skipped_3e89df(String arg0) {
    return '（跳过 $arg0 项）';
  }

  @override
  String get region_hk => '香港';

  @override
  String get region_jp => '日本';

  @override
  String get region_us => '美国';

  @override
  String get region_sg => '新加坡';

  @override
  String get region_tw => '台湾';

  @override
  String get region_kr => '韩国';

  @override
  String get region_gb => '英国';

  @override
  String get region_de => '德国';

  @override
  String get region_fr => '法国';

  @override
  String get region_ca => '加拿大';

  @override
  String get region_au => '澳大利亚';

  @override
  String get region_nl => '荷兰';

  @override
  String get region_ru => '俄罗斯';

  @override
  String get region_tr => '土耳其';

  @override
  String get region_in => '印度';

  @override
  String get region_other => '其他';

  @override
  String get dns_cloudflare_label => 'Cloudflare (1.1.1.1)';

  @override
  String get dns_google_label => 'Google (8.8.8.8)';

  @override
  String get dns_quad9_label => 'Quad9 (9.9.9.9)';

  @override
  String get dns_custom_label => '自定义 DNS…';

  @override
  String get dns_ali_label => '阿里 DNS (223.5.5.5)';

  @override
  String get dns_dnspod_label => 'DNSPod (119.29.29.29)';

  @override
  String get dns_system_label => '系统本地 DNS';

  @override
  String get accent_obsidian => '曜石';

  @override
  String get accent_emerald => '翡翠';

  @override
  String get accent_cobalt => 'Google 蓝';

  @override
  String get accent_amber => '琥珀';

  @override
  String get scene_ai_title => 'AI 服务';

  @override
  String get scene_ai_desc => 'OpenAI · Claude · Gemini · Cursor';

  @override
  String get scene_dev_title => '开发与技术服务';

  @override
  String get scene_dev_desc => 'GitHub · Docker · npm · PyPI';

  @override
  String get scene_streaming_title => '流媒体';

  @override
  String get scene_streaming_desc => 'YouTube · Netflix · Disney+ · Spotify';

  @override
  String get scene_cn_lan_title => '国内与局域网';

  @override
  String get scene_cn_lan_desc => '大陆站点、私有网段与本地地址直连';

  @override
  String get scene_ads_title => '广告与追踪拦截';

  @override
  String get scene_ads_desc => '拦截常见广告、统计与追踪域名';

  @override
  String get ruleset_ai_global => 'AI 服务（海外）';

  @override
  String get ruleset_dev => '开发者服务';

  @override
  String get ruleset_cn_domain => '中国大陆域名';

  @override
  String get ruleset_cn_ip => '中国大陆 IP';

  @override
  String get ruleset_ads => '广告与追踪';

  @override
  String get match_domain_suffix => '域名后缀';

  @override
  String get match_domain => '完整域名';

  @override
  String get match_domain_keyword => '域名关键词';

  @override
  String get match_domain_regex => '域名正则';

  @override
  String get match_ip_cidr => 'IP / CIDR';

  @override
  String get match_port => '目标端口';

  @override
  String get match_process_name => '进程名';

  @override
  String get match_package_name => '应用包名';

  @override
  String get built_in_apps_title => '常用应用与 Google 服务';

  @override
  String get network_core_status => '内核状态';

  @override
  String get network_dns_lookup => 'DNS 解析';

  @override
  String get network_connectivity => '网络连通性';

  @override
  String get network_exit_ip => '出口 IP';

  @override
  String get network_active_latency => '当前节点延迟';

  @override
  String get nav_connect => '连接';

  @override
  String get nav_proxies => '线路';

  @override
  String get nav_settings => '设置';

  @override
  String get group_kind_auto => '自动优选';

  @override
  String get group_kind_failover => '故障转移';

  @override
  String get group_kind_manual => '手动选择';

  @override
  String group_summary_nodes_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  ) {
    return '$arg0 · $arg1 节点$arg2';
  }

  @override
  String group_target_subtitle_arg0_arg1(String arg0, String arg1) {
    return '$arg0 · $arg1 个节点';
  }

  @override
  String group_nodes_count_kind_arg0_arg1(String arg0, String arg1) {
    return '$arg0 节点 · $arg1';
  }

  @override
  String group_current_suffix_arg0(String arg0) {
    return ' · 当前 $arg0';
  }

  @override
  String get update_failed_suffix => ' · 上次失败';

  @override
  String subscription_status_line_arg0_arg1_arg2_arg3(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  ) {
    return '$arg0 节点$arg1 · 更新 $arg2$arg3';
  }

  @override
  String restore_webdav_confirm_arg0(String arg0) {
    return '$arg0\n将覆盖当前配置（恢复前会自动创建本地快照，且不含敏感凭据）。';
  }

  @override
  String restore_lan_confirm_arg0(String arg0) {
    return '$arg0\n将覆盖当前配置（恢复前会自动创建本地快照）。';
  }

  @override
  String subscription_parse_failed_arg0(String arg0) {
    return '订阅解析失败$arg0';
  }

  @override
  String no_supported_nodes_arg0(String arg0) {
    return '未识别到可用节点$arg0';
  }

  @override
  String get native_state_connecting => '正在连接';

  @override
  String get native_state_connected => '已连接';

  @override
  String get native_state_disconnecting => '正在断开';

  @override
  String get native_mode_global => '全局模式';

  @override
  String get native_mode_direct => '直连模式';

  @override
  String get native_mode_auto => '自动模式';

  @override
  String get native_action_disconnect => '断开连接';

  @override
  String get native_action_cycle_mode => '切换模式';

  @override
  String get native_channel_name => 'Routa VPN 状态';

  @override
  String get native_channel_description => 'VPN 连接状态与实时速率';

  @override
  String get native_tile_connecting => '正在连接…';

  @override
  String get native_tile_disconnecting => '正在断开…';

  @override
  String get native_tile_off => '已关闭';

  @override
  String get native_config_check_timeout => '配置校验超时';

  @override
  String get native_activity_destroyed => '页面已关闭';

  @override
  String backup_exported_time_arg0(String arg0) {
    return '导出时间：$arg0';
  }

  @override
  String backup_summary_counts_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  ) {
    return '$arg0 个订阅 · $arg1 个节点 · $arg2 条自定义规则';
  }

  @override
  String get same_signature_update_hint => 'Android 覆盖更新需使用与当前安装包相同的签名';

  @override
  String get notifications_disabled_title => '通知权限已关闭';

  @override
  String get notifications_disabled_subtitle => '点此前往系统设置开启，以显示实时速率与快捷操作';

  @override
  String get system_notification_settings => '系统通知设置';

  @override
  String get power_saver_subtitle_desktop => '非连接/活动页和后台时停止实时遥测与日志流，降低轮询频率';

  @override
  String get confirm_close_all_connections => '确认关闭当前所有活跃连接？';

  @override
  String get confirm_clear_history => '确认清空所有连接历史记录？';

  @override
  String get confirm_clear_logs => '确认清空所有日志？';

  @override
  String get confirm_delete_custom_rule => '确认删除这条自定义规则？';

  @override
  String get core_redetected => '已重新检测内核';

  @override
  String get export_diagnostic_logs_title => '导出诊断日志';

  @override
  String get native_vpn_service_crashed => 'VPN 服务异常崩溃后已停止';

  @override
  String get native_vpn_repeated_restart => 'VPN 服务连续异常重启，已停止';
}
