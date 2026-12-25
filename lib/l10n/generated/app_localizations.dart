import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @imported_arg0_groups_arg1_rules_22fdf7.
  ///
  /// In zh, this message translates to:
  /// **' · 导入 {arg0} 个节点组 / {arg1} 条规则'**
  String imported_arg0_groups_arg1_rules_22fdf7(String arg0, String arg1);

  /// No description provided for @auth_key_tskey_empty_to_clear_a8b84f.
  ///
  /// In zh, this message translates to:
  /// **'Auth Key（tskey-…，留空清除）'**
  String get auth_key_tskey_empty_to_clear_a8b84f;

  /// No description provided for @dns_url_https_tls_udp_ip_1fb4df.
  ///
  /// In zh, this message translates to:
  /// **'DNS 地址（https:// / tls:// / udp:// / 纯 IP）'**
  String get dns_url_https_tls_udp_ip_1fb4df;

  /// No description provided for @dns_test_failed_no_preset_is_reachab_79e1bb.
  ///
  /// In zh, this message translates to:
  /// **'DNS 测速失败：预设服务器均不可达'**
  String get dns_test_failed_no_preset_is_reachab_79e1bb;

  /// No description provided for @dns_leak_protection_2a98fe.
  ///
  /// In zh, this message translates to:
  /// **'DNS 防泄露'**
  String get dns_leak_protection_2a98fe;

  /// No description provided for @exit_node_name_or_ip_empty_to_disabl_51b829.
  ///
  /// In zh, this message translates to:
  /// **'Exit Node 名称或 IP（留空关闭）'**
  String get exit_node_name_or_ip_empty_to_disabl_51b829;

  /// No description provided for @gplv3_hiddify_sing_box_no_telemetry_a48c53.
  ///
  /// In zh, this message translates to:
  /// **'GPLv3 · 基于 hiddify-sing-box · 零遥测'**
  String get gplv3_hiddify_sing_box_no_telemetry_a48c53;

  /// No description provided for @github_releases_api_or_manifest_json_679778.
  ///
  /// In zh, this message translates to:
  /// **'GitHub Releases API 或 JSON 清单（留空禁用）'**
  String get github_releases_api_or_manifest_json_679778;

  /// No description provided for @http_204_urls_need_fewer_handshakes_c0a9cd.
  ///
  /// In zh, this message translates to:
  /// **'HTTP 204 地址握手更少、测速更快；HTTPS 更严格但延迟会偏高。默认地址已优先使用 HTTP。'**
  String get http_204_urls_need_fewer_handshakes_c0a9cd;

  /// No description provided for @invalid_json_arg0_2d098b.
  ///
  /// In zh, this message translates to:
  /// **'JSON 无效：{arg0}'**
  String invalid_json_arg0_2d098b(String arg0);

  /// No description provided for @mtu_range_1280_9000_badbb1.
  ///
  /// In zh, this message translates to:
  /// **'MTU 范围 1280–9000'**
  String get mtu_range_1280_9000_badbb1;

  /// No description provided for @mtu_1280_9000_b842a0.
  ///
  /// In zh, this message translates to:
  /// **'MTU（1280–9000）'**
  String get mtu_1280_9000_b842a0;

  /// No description provided for @outbound_json_cc9eaa.
  ///
  /// In zh, this message translates to:
  /// **'Outbound JSON'**
  String get outbound_json_cc9eaa;

  /// No description provided for @routa_collects_no_usage_analytics_de_abe32f.
  ///
  /// In zh, this message translates to:
  /// **'Routa 不收集使用统计、设备标识或行为数据，也不包含第三方分析或广告 SDK。'**
  String get routa_collects_no_usage_analytics_de_abe32f;

  /// No description provided for @tls_certificate_verification_failed_343fa2.
  ///
  /// In zh, this message translates to:
  /// **'TLS 证书校验失败，请检查节点 SNI / 证书配置或系统时间。'**
  String get tls_certificate_verification_failed_343fa2;

  /// No description provided for @tun_mode_04852f.
  ///
  /// In zh, this message translates to:
  /// **'TUN 模式'**
  String get tun_mode_04852f;

  /// No description provided for @tailscale_is_compiled_into_the_core_0967c0.
  ///
  /// In zh, this message translates to:
  /// **'Tailscale 由订阅配置编译为内核出站，修改后重新连接生效。'**
  String get tailscale_is_compiled_into_the_core_0967c0;

  /// No description provided for @ui_process_vpn_process_pss_559fbf.
  ///
  /// In zh, this message translates to:
  /// **'UI 进程 + :vpn 进程 PSS'**
  String get ui_process_vpn_process_pss_559fbf;

  /// No description provided for @ui_process_routa_core_exe_working_se_e34a5b.
  ///
  /// In zh, this message translates to:
  /// **'UI 进程 + routa-core.exe 工作集'**
  String get ui_process_routa_core_exe_working_se_e34a5b;

  /// No description provided for @vpn_for_tunneling_notifications_for_76b677.
  ///
  /// In zh, this message translates to:
  /// **'VPN 用于承载代理；通知用于显示连接状态与速率；相机仅用于扫码；已安装应用列表用于分应用代理与应用分流（图标按需读取、不上传）；安装权限用于应用内更新。'**
  String get vpn_for_tunneling_notifications_for_76b677;

  /// No description provided for @webdav_sync_752f9c.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 同步'**
  String get webdav_sync_752f9c;

  /// No description provided for @webdav_url_b89dce.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 地址'**
  String get webdav_url_b89dce;

  /// No description provided for @webdav_password_314dcb.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 密码'**
  String get webdav_password_314dcb;

  /// No description provided for @webdav_username_bbd6b8.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 用户名'**
  String get webdav_username_bbd6b8;

  /// No description provided for @webdav_authentication_failed_fa31de.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 认证失败，请检查用户名与密码'**
  String get webdav_authentication_failed_fa31de;

  /// No description provided for @webdav_connection_ok_71126c.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 连接正常'**
  String get webdav_connection_ok_71126c;

  /// No description provided for @tun_mode_on_windows_creates_a_virtua_a8d6f9.
  ///
  /// In zh, this message translates to:
  /// **'Windows TUN 模式会创建虚拟网卡，需要以管理员身份重启 Routa。是否立即重启？'**
  String get tun_mode_on_windows_creates_a_virtua_a8d6f9;

  /// No description provided for @tun_mode_on_windows_requires_adminis_43be45.
  ///
  /// In zh, this message translates to:
  /// **'Windows TUN 模式需要管理员权限，请在「设置 → 高级连接」中以管理员身份重启。'**
  String get tun_mode_on_windows_requires_adminis_43be45;

  /// No description provided for @invalid_server_port_5d2a73.
  ///
  /// In zh, this message translates to:
  /// **'server_port 无效'**
  String get invalid_server_port_5d2a73;

  /// No description provided for @sing_box_outbounds_3c531d.
  ///
  /// In zh, this message translates to:
  /// **'sing-box 出站列表'**
  String get sing_box_outbounds_3c531d;

  /// No description provided for @en_7b333c.
  ///
  /// In zh, this message translates to:
  /// **'zh-CN'**
  String get en_7b333c;

  /// No description provided for @arg0_nodes_217302.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 个节点'**
  String arg0_nodes_217302(String arg0);

  /// No description provided for @arg0_subscriptions_arg1_nodes_c366d4.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 个订阅 · {arg1} 个节点'**
  String arg0_subscriptions_arg1_nodes_c366d4(String arg0, String arg1);

  /// No description provided for @arg0_scenes_a7f759.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 场景'**
  String arg0_scenes_a7f759(String arg0);

  /// No description provided for @arg0_d_left_ddc2ec.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 天后到期'**
  String arg0_d_left_ddc2ec(String arg0);

  /// No description provided for @arg0_custom_rules_cafa9a.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 条自定义规则'**
  String arg0_custom_rules_cafa9a(String arg0);

  /// No description provided for @the_snapshot_from_arg0_will_replace_9088b7.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 的快照将覆盖当前配置（恢复前会再次保存当前状态）。'**
  String the_snapshot_from_arg0_will_replace_9088b7(String arg0);

  /// No description provided for @arg0_nodes_bf5930.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 节点'**
  String arg0_nodes_bf5930(String arg0);

  /// No description provided for @arg0_nodes_lowest_latency_cf4b66.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 节点 · 自动选择最低延迟'**
  String arg0_nodes_lowest_latency_cf4b66(String arg0);

  /// No description provided for @upload_983a55.
  ///
  /// In zh, this message translates to:
  /// **'上传'**
  String get upload_983a55;

  /// No description provided for @upload_392181.
  ///
  /// In zh, this message translates to:
  /// **'上传到云端'**
  String get upload_392181;

  /// No description provided for @last_synced_arg0_965546.
  ///
  /// In zh, this message translates to:
  /// **'上次同步：{arg0}'**
  String last_synced_arg0_965546(String arg0);

  /// No description provided for @last_update_failed_arg0_85eb8a.
  ///
  /// In zh, this message translates to:
  /// **'上次更新失败：{arg0}'**
  String last_update_failed_arg0_85eb8a(String arg0);

  /// No description provided for @download_db4ce6.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get download_db4ce6;

  /// No description provided for @loading_0afa9b.
  ///
  /// In zh, this message translates to:
  /// **'下载中'**
  String get loading_0afa9b;

  /// No description provided for @download_install_fe95ce.
  ///
  /// In zh, this message translates to:
  /// **'下载并安装'**
  String get download_install_fe95ce;

  /// No description provided for @none_fa470b.
  ///
  /// In zh, this message translates to:
  /// **'不使用'**
  String get none_fa470b;

  /// No description provided for @unsupported_type_7fa2f2.
  ///
  /// In zh, this message translates to:
  /// **'不支持的协议类型'**
  String get unsupported_type_7fa2f2;

  /// No description provided for @bypass_the_proxy_9cdeaf.
  ///
  /// In zh, this message translates to:
  /// **'不经过代理，直接访问'**
  String get bypass_the_proxy_9cdeaf;

  /// No description provided for @ports_must_be_different_a41763.
  ///
  /// In zh, this message translates to:
  /// **'不能与另一个端口相同'**
  String get ports_must_be_different_a41763;

  /// No description provided for @cannot_be_empty_fedf41.
  ///
  /// In zh, this message translates to:
  /// **'不能为空'**
  String get cannot_be_empty_fedf41;

  /// No description provided for @connect_both_devices_to_the_same_wi_c6a25e.
  ///
  /// In zh, this message translates to:
  /// **'两台设备连接同一 Wi-Fi，一台生成二维码/链接，另一台扫码或粘贴链接即可恢复。分享链接 5 分钟内有效且只能使用一次。'**
  String get connect_both_devices_to_the_same_wi_c6a25e;

  /// No description provided for @strict_dns_9dbdef.
  ///
  /// In zh, this message translates to:
  /// **'严格 DNS'**
  String get strict_dns_9dbdef;

  /// No description provided for @strict_route_cd6e67.
  ///
  /// In zh, this message translates to:
  /// **'严格路由'**
  String get strict_route_cd6e67;

  /// No description provided for @theme_99fb78.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get theme_99fb78;

  /// No description provided for @this_transfer_link_is_invalid_or_exp_5feaf7.
  ///
  /// In zh, this message translates to:
  /// **'二维码/链接已失效或无效'**
  String get this_transfer_link_is_invalid_or_exp_5feaf7;

  /// No description provided for @qr_code_d1dfac.
  ///
  /// In zh, this message translates to:
  /// **'二维码分享'**
  String get qr_code_d1dfac;

  /// No description provided for @remote_and_local_timestamps_are_clos_0fb6c7.
  ///
  /// In zh, this message translates to:
  /// **'云端与本地时间接近，请手动选择要保留的版本'**
  String get remote_and_local_timestamps_are_clos_0fb6c7;

  /// No description provided for @remote_backup_93d3f2.
  ///
  /// In zh, this message translates to:
  /// **'云端备份'**
  String get remote_backup_93d3f2;

  /// No description provided for @remote_backup_is_newer_timestamp_pol_e338f9.
  ///
  /// In zh, this message translates to:
  /// **'云端备份更新（时间戳优先）'**
  String get remote_backup_is_newer_timestamp_pol_e338f9;

  /// No description provided for @no_remote_backup_yet_uploaded_local_5429f1.
  ///
  /// In zh, this message translates to:
  /// **'云端没有备份，已上传本地配置'**
  String get no_remote_backup_yet_uploaded_local_5429f1;

  /// No description provided for @no_backup_file_exists_on_the_server_a12e72.
  ///
  /// In zh, this message translates to:
  /// **'云端还没有备份文件'**
  String get no_backup_file_exists_on_the_server_a12e72;

  /// No description provided for @updates_only_while_the_screen_is_on_6812fd.
  ///
  /// In zh, this message translates to:
  /// **'仅亮屏时刷新，息屏自动暂停'**
  String get updates_only_while_the_screen_is_on_6812fd;

  /// No description provided for @arg0_proxied_00495f.
  ///
  /// In zh, this message translates to:
  /// **'仅代理 {arg0} 个应用'**
  String arg0_proxied_00495f(String arg0);

  /// No description provided for @proxy_selected_apps_only_559534.
  ///
  /// In zh, this message translates to:
  /// **'仅代理所选应用'**
  String get proxy_selected_apps_only_559534;

  /// No description provided for @only_connects_when_you_ask_d1ba60.
  ///
  /// In zh, this message translates to:
  /// **'仅在你主动操作时联网'**
  String get only_connects_when_you_ask_d1ba60;

  /// No description provided for @available_only_19cb4f.
  ///
  /// In zh, this message translates to:
  /// **'仅看可用'**
  String get available_only_19cb4f;

  /// No description provided for @core_binary_still_not_found_d9dbf4.
  ///
  /// In zh, this message translates to:
  /// **'仍未找到内核文件'**
  String get core_binary_still_not_found_d9dbf4;

  /// No description provided for @restore_configuration_from_a_json_fi_e5bf0a.
  ///
  /// In zh, this message translates to:
  /// **'从 JSON 文件恢复配置'**
  String get restore_configuration_from_a_json_fi_e5bf0a;

  /// No description provided for @restore_backup_from_webdav_81e74e.
  ///
  /// In zh, this message translates to:
  /// **'从 WebDAV 恢复备份？'**
  String get restore_backup_from_webdav_81e74e;

  /// No description provided for @restore_ec3f63.
  ///
  /// In zh, this message translates to:
  /// **'从云端恢复'**
  String get restore_ec3f63;

  /// No description provided for @import_from_another_device_fbcba7.
  ///
  /// In zh, this message translates to:
  /// **'从另一台设备导入'**
  String get import_from_another_device_fbcba7;

  /// No description provided for @import_from_device_4e97c6.
  ///
  /// In zh, this message translates to:
  /// **'从另一台设备导入'**
  String get import_from_device_4e97c6;

  /// No description provided for @pick_nodes_from_all_subscriptions_adf5e1.
  ///
  /// In zh, this message translates to:
  /// **'从所有订阅勾选节点'**
  String get pick_nodes_from_all_subscriptions_adf5e1;

  /// No description provided for @proxy_mode_ecb611.
  ///
  /// In zh, this message translates to:
  /// **'代理模式'**
  String get proxy_mode_ecb611;

  /// No description provided for @restart_as_admin_ae9231.
  ///
  /// In zh, this message translates to:
  /// **'以管理员重启'**
  String get restart_as_admin_ae9231;

  /// No description provided for @transport_abb6f3.
  ///
  /// In zh, this message translates to:
  /// **'传输'**
  String get transport_abb6f3;

  /// No description provided for @e_g_10_0_0_0_8_e5741d.
  ///
  /// In zh, this message translates to:
  /// **'例如 10.0.0.0/8'**
  String get e_g_10_0_0_0_8_e5741d;

  /// No description provided for @e_g_443_or_8000_9000_aa1097.
  ///
  /// In zh, this message translates to:
  /// **'例如 443 或 8000:9000'**
  String get e_g_443_or_8000_9000_aa1097;

  /// No description provided for @e_g_api_example_com_c71560.
  ///
  /// In zh, this message translates to:
  /// **'例如 ^api\\.example\\.com\$'**
  String get e_g_api_example_com_c71560;

  /// No description provided for @e_g_api_example_com_5c0105.
  ///
  /// In zh, this message translates to:
  /// **'例如 api.example.com'**
  String get e_g_api_example_com_5c0105;

  /// No description provided for @e_g_chrome_exe_6bce60.
  ///
  /// In zh, this message translates to:
  /// **'例如 chrome.exe'**
  String get e_g_chrome_exe_6bce60;

  /// No description provided for @e_g_com_tencent_mm_1f95fe.
  ///
  /// In zh, this message translates to:
  /// **'例如 com.tencent.mm'**
  String get e_g_com_tencent_mm_1f95fe;

  /// No description provided for @e_g_google_5e0d9d.
  ///
  /// In zh, this message translates to:
  /// **'例如 google'**
  String get e_g_google_5e0d9d;

  /// No description provided for @e_g_openai_com_09b1fc.
  ///
  /// In zh, this message translates to:
  /// **'例如 openai.com'**
  String get e_g_openai_com_09b1fc;

  /// No description provided for @e_g_my_streaming_rules_2ba480.
  ///
  /// In zh, this message translates to:
  /// **'例如 我的流媒体规则'**
  String get e_g_my_streaming_rules_2ba480;

  /// No description provided for @e_g_japan_iplc_01_b13695.
  ///
  /// In zh, this message translates to:
  /// **'例如 日本 IPLC 01'**
  String get e_g_japan_iplc_01_b13695;

  /// No description provided for @e_g_gaming_ae8744.
  ///
  /// In zh, this message translates to:
  /// **'例如 游戏加速'**
  String get e_g_gaming_ae8744;

  /// No description provided for @e_g_ai_fast_low_rate_jp_us_auto_b7f044.
  ///
  /// In zh, this message translates to:
  /// **'例如：AI 专线 / 低倍率 / 日美自动'**
  String get e_g_ai_fast_low_rate_jp_us_auto_b7f044;

  /// No description provided for @e_g_iplc_or_0_2x_ac4017.
  ///
  /// In zh, this message translates to:
  /// **'例如：IPLC 或 0.2x'**
  String get e_g_iplc_or_0_2x_ac4017;

  /// No description provided for @e_g_pin_work_apps_to_japan_b505bd.
  ///
  /// In zh, this message translates to:
  /// **'例如：给工作软件固定走日本节点'**
  String get e_g_pin_work_apps_to_japan_b505bd;

  /// No description provided for @save_78ee9d.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save_78ee9d;

  /// No description provided for @save_a_json_backup_to_local_files_or_7dd7a8.
  ///
  /// In zh, this message translates to:
  /// **'保存 JSON 备份到本机或云盘'**
  String get save_a_json_backup_to_local_files_or_7dd7a8;

  /// No description provided for @save_7921fb.
  ///
  /// In zh, this message translates to:
  /// **'保存修改'**
  String get save_7921fb;

  /// No description provided for @save_scene_d2ad8d.
  ///
  /// In zh, this message translates to:
  /// **'保存场景'**
  String get save_scene_d2ad8d;

  /// No description provided for @save_app_rule_23c626.
  ///
  /// In zh, this message translates to:
  /// **'保存应用规则'**
  String get save_app_rule_23c626;

  /// No description provided for @save_group_6c41c9.
  ///
  /// In zh, this message translates to:
  /// **'保存节点组'**
  String get save_group_6c41c9;

  /// No description provided for @save_rule_a47bb6.
  ///
  /// In zh, this message translates to:
  /// **'保存规则'**
  String get save_rule_a47bb6;

  /// No description provided for @keep_b09c3b.
  ///
  /// In zh, this message translates to:
  /// **'保留份数'**
  String get keep_b09c3b;

  /// No description provided for @restarts_the_vpn_connection_when_cha_76cf87.
  ///
  /// In zh, this message translates to:
  /// **'修改后会重启 VPN 连接'**
  String get restarts_the_vpn_connection_when_cha_76cf87;

  /// No description provided for @modified_arg0_583aaa.
  ///
  /// In zh, this message translates to:
  /// **'修改时间：{arg0}'**
  String modified_arg0_583aaa(String arg0);

  /// No description provided for @changing_url_or_fetch_settings_re_fe_4616b7.
  ///
  /// In zh, this message translates to:
  /// **'修改链接或抓取设置后会自动重新拉取节点'**
  String get changing_url_or_fetch_settings_re_fe_4616b7;

  /// No description provided for @disable_subscription_1b5c41.
  ///
  /// In zh, this message translates to:
  /// **'停用订阅'**
  String get disable_subscription_1b5c41;

  /// No description provided for @let_devices_on_your_lan_use_the_mixe_9c2552.
  ///
  /// In zh, this message translates to:
  /// **'允许同一局域网设备使用混合端口'**
  String get let_devices_on_your_lan_use_the_mixe_9c2552;

  /// No description provided for @allow_lan_4f1432.
  ///
  /// In zh, this message translates to:
  /// **'允许局域网'**
  String get allow_lan_4f1432;

  /// No description provided for @final_ce9607.
  ///
  /// In zh, this message translates to:
  /// **'兜底策略'**
  String get final_ce9607;

  /// No description provided for @final_policy_a9685b.
  ///
  /// In zh, this message translates to:
  /// **'兜底策略'**
  String get final_policy_a9685b;

  /// No description provided for @global_5075eb.
  ///
  /// In zh, this message translates to:
  /// **'全局'**
  String get global_5075eb;

  /// No description provided for @global_fa0fe5.
  ///
  /// In zh, this message translates to:
  /// **'全局模式'**
  String get global_fa0fe5;

  /// No description provided for @global_mode_e5160a.
  ///
  /// In zh, this message translates to:
  /// **'全局模式'**
  String get global_mode_e5160a;

  /// No description provided for @all_c719bd.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get all_c719bd;

  /// No description provided for @public_key_53e474.
  ///
  /// In zh, this message translates to:
  /// **'公钥 (Public Key)'**
  String get public_key_53e474;

  /// No description provided for @about_11b2a4.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get about_11b2a4;

  /// No description provided for @keyword_21e15b.
  ///
  /// In zh, this message translates to:
  /// **'关键词'**
  String get keyword_21e15b;

  /// No description provided for @close_3d24bb.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close_3d24bb;

  /// No description provided for @off_4b212d.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get off_4b212d;

  /// No description provided for @closed_cb6b28.
  ///
  /// In zh, this message translates to:
  /// **'关闭于'**
  String get closed_cb6b28;

  /// No description provided for @when_off_open_it_from_diagnostics_co_e55ba9.
  ///
  /// In zh, this message translates to:
  /// **'关闭后仅从诊断与内核进入'**
  String get when_off_open_it_from_diagnostics_co_e55ba9;

  /// No description provided for @hide_node_on_lock_screen_and_notific_e14a68.
  ///
  /// In zh, this message translates to:
  /// **'关闭后锁屏与通知栏不显示节点'**
  String get hide_node_on_lock_screen_and_notific_e14a68;

  /// No description provided for @minimize_to_tray_on_close_6e2cdc.
  ///
  /// In zh, this message translates to:
  /// **'关闭时最小化到托盘'**
  String get minimize_to_tray_on_close_6e2cdc;

  /// No description provided for @memory_usage_d18616.
  ///
  /// In zh, this message translates to:
  /// **'内存占用'**
  String get memory_usage_d18616;

  /// No description provided for @payload_is_empty_a347a8.
  ///
  /// In zh, this message translates to:
  /// **'内容为空'**
  String get payload_is_empty_a347a8;

  /// No description provided for @core_abe8de.
  ///
  /// In zh, this message translates to:
  /// **'内核'**
  String get core_abe8de;

  /// No description provided for @core_startup_timed_out_check_activit_7fdfe4.
  ///
  /// In zh, this message translates to:
  /// **'内核启动超时，请在「监控 → 日志」查看详细错误原因。'**
  String get core_startup_timed_out_check_activit_7fdfe4;

  /// No description provided for @core_heap_159dcd.
  ///
  /// In zh, this message translates to:
  /// **'内核堆内存'**
  String get core_heap_159dcd;

  /// No description provided for @core_log_level_733a5b.
  ///
  /// In zh, this message translates to:
  /// **'内核日志级别'**
  String get core_log_level_733a5b;

  /// No description provided for @core_output_667d5d.
  ///
  /// In zh, this message translates to:
  /// **'内核输出'**
  String get core_output_667d5d;

  /// No description provided for @inline_domains_always_active_8b8d40.
  ///
  /// In zh, this message translates to:
  /// **'内置域名（始终生效）'**
  String get inline_domains_always_active_8b8d40;

  /// No description provided for @built_in_rules_335793.
  ///
  /// In zh, this message translates to:
  /// **'内置规则'**
  String get built_in_rules_335793;

  /// No description provided for @built_in_rules_off_selection_kept_d62db6.
  ///
  /// In zh, this message translates to:
  /// **'内置规则已关闭，已选应用保留'**
  String get built_in_rules_off_selection_kept_d62db6;

  /// No description provided for @built_in_rules_on_8c5325.
  ///
  /// In zh, this message translates to:
  /// **'内置规则已开启'**
  String get built_in_rules_on_8c5325;

  /// No description provided for @conflict_policy_6aa19e.
  ///
  /// In zh, this message translates to:
  /// **'冲突策略'**
  String get conflict_policy_6aa19e;

  /// No description provided for @conflict_policy_is_set_to_manual_69afdb.
  ///
  /// In zh, this message translates to:
  /// **'冲突策略为手动选择'**
  String get conflict_policy_is_set_to_manual_69afdb;

  /// No description provided for @conflict_per_app_proxy_is_in_allow_l_81c720.
  ///
  /// In zh, this message translates to:
  /// **'冲突：当前为「仅代理所选应用」白名单模式，该应用不在白名单中，不会经过 VPN。'**
  String get conflict_per_app_proxy_is_in_allow_l_81c720;

  /// No description provided for @conflict_this_app_bypasses_the_vpn_v_d94e1d.
  ///
  /// In zh, this message translates to:
  /// **'冲突：该应用在「分应用代理黑名单」中，会被 VPN 完全绕过，应用分流规则不会生效。'**
  String get conflict_this_app_bypasses_the_vpn_v_d94e1d;

  /// No description provided for @destination_62dd85.
  ///
  /// In zh, this message translates to:
  /// **'出口动作'**
  String get destination_62dd85;

  /// No description provided for @exit_ip_check_failed_607ae5.
  ///
  /// In zh, this message translates to:
  /// **'出口检测失败'**
  String get exit_ip_check_failed_607ae5;

  /// No description provided for @exit_ip_check_failed_connection_may_f67b53.
  ///
  /// In zh, this message translates to:
  /// **'出口检测失败：连接可能未建立'**
  String get exit_ip_check_failed_connection_may_f67b53;

  /// No description provided for @share_this_device_7d8958.
  ///
  /// In zh, this message translates to:
  /// **'分享当前配置'**
  String get share_this_device_7d8958;

  /// No description provided for @the_share_has_ended_or_was_already_u_04b644.
  ///
  /// In zh, this message translates to:
  /// **'分享端已关闭或已被使用，请重新发起分享'**
  String get the_share_has_ended_or_was_already_u_04b644;

  /// No description provided for @share_link_6829e9.
  ///
  /// In zh, this message translates to:
  /// **'分享链接'**
  String get share_link_6829e9;

  /// No description provided for @share_links_b3da2c.
  ///
  /// In zh, this message translates to:
  /// **'分享链接'**
  String get share_links_b3da2c;

  /// No description provided for @link_f7c5c2.
  ///
  /// In zh, this message translates to:
  /// **'分享链接'**
  String get link_f7c5c2;

  /// No description provided for @per_app_proxy_3617fe.
  ///
  /// In zh, this message translates to:
  /// **'分应用代理'**
  String get per_app_proxy_3617fe;

  /// No description provided for @per_app_allow_list_mode_has_no_apps_0a47ef.
  ///
  /// In zh, this message translates to:
  /// **'分应用代理处于白名单模式但未选择任何应用，请先选择应用。'**
  String get per_app_allow_list_mode_has_no_apps_0a47ef;

  /// No description provided for @routing_94d905.
  ///
  /// In zh, this message translates to:
  /// **'分流'**
  String get routing_94d905;

  /// No description provided for @routing_rules_1176b4.
  ///
  /// In zh, this message translates to:
  /// **'分流与规则'**
  String get routing_rules_1176b4;

  /// No description provided for @switch_failed_arg0_31cb58.
  ///
  /// In zh, this message translates to:
  /// **'切换失败：{arg0}'**
  String switch_failed_arg0_31cb58(String arg0);

  /// No description provided for @change_the_filter_or_select_more_app_e2cdd0.
  ///
  /// In zh, this message translates to:
  /// **'切换筛选条件或选择更多应用'**
  String get change_the_filter_or_select_more_app_e2cdd0;

  /// No description provided for @switch_node_3d9ca2.
  ///
  /// In zh, this message translates to:
  /// **'切换节点'**
  String get switch_node_3d9ca2;

  /// No description provided for @snapshot_failed_arg0_b1d90a.
  ///
  /// In zh, this message translates to:
  /// **'创建快照失败：{arg0}'**
  String snapshot_failed_arg0_b1d90a(String arg0);

  /// No description provided for @delete_7a8c3e.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete_7a8c3e;

  /// No description provided for @delete_arg0_b17ee5.
  ///
  /// In zh, this message translates to:
  /// **'删除「{arg0}」？'**
  String delete_arg0_b17ee5(String arg0);

  /// No description provided for @delete_snapshot_768c35.
  ///
  /// In zh, this message translates to:
  /// **'删除此快照'**
  String get delete_snapshot_768c35;

  /// No description provided for @delete_custom_rule_set_209c63.
  ///
  /// In zh, this message translates to:
  /// **'删除自定义规则集？'**
  String get delete_custom_rule_set_209c63;

  /// No description provided for @delete_node_d10ecd.
  ///
  /// In zh, this message translates to:
  /// **'删除节点'**
  String get delete_node_d10ecd;

  /// No description provided for @delete_this_snapshot_ec1251.
  ///
  /// In zh, this message translates to:
  /// **'删除该快照？'**
  String get delete_this_snapshot_ec1251;

  /// No description provided for @ongoing_notification_0dc31b.
  ///
  /// In zh, this message translates to:
  /// **'前台通知'**
  String get ongoing_notification_0dc31b;

  /// No description provided for @add_to_allow_list_save_f2839a.
  ///
  /// In zh, this message translates to:
  /// **'加入白名单并保存'**
  String get add_to_allow_list_save_f2839a;

  /// No description provided for @method_de1f05.
  ///
  /// In zh, this message translates to:
  /// **'加密方式'**
  String get method_de1f05;

  /// No description provided for @dynamic_keyword_filter_optional_d49cf1.
  ///
  /// In zh, this message translates to:
  /// **'动态关键词筛选（可选）'**
  String get dynamic_keyword_filter_optional_d49cf1;

  /// No description provided for @dynamic_color_234e5b.
  ///
  /// In zh, this message translates to:
  /// **'动态取色'**
  String get dynamic_color_234e5b;

  /// No description provided for @status_and_logs_without_keys_or_node_3a31b5.
  ///
  /// In zh, this message translates to:
  /// **'包含状态与日志，不含密钥与节点凭据'**
  String get status_and_logs_without_keys_or_node_3a31b5;

  /// No description provided for @value_0d4e9b.
  ///
  /// In zh, this message translates to:
  /// **'匹配值'**
  String get value_0d4e9b;

  /// No description provided for @protocol_b0da83.
  ///
  /// In zh, this message translates to:
  /// **'协议'**
  String get protocol_b0da83;

  /// No description provided for @type_31e4b0.
  ///
  /// In zh, this message translates to:
  /// **'协议类型'**
  String get type_31e4b0;

  /// No description provided for @history_arg0_b7551e.
  ///
  /// In zh, this message translates to:
  /// **'历史 ({arg0})'**
  String history_arg0_b7551e(String arg0);

  /// No description provided for @raw_sing_box_outbound_json_14851f.
  ///
  /// In zh, this message translates to:
  /// **'原始 sing-box Outbound JSON（可粘贴完整配置或编辑字段）'**
  String get raw_sing_box_outbound_json_14851f;

  /// No description provided for @update_available_31cc6f.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本'**
  String get update_available_31cc6f;

  /// No description provided for @new_version_v_arg0_available_919b02.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 v{arg0}'**
  String new_version_v_arg0_available_919b02(String arg0);

  /// No description provided for @cancel_029402.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel_029402;

  /// No description provided for @cancel_download_075830.
  ///
  /// In zh, this message translates to:
  /// **'取消下载'**
  String get cancel_download_075830;

  /// No description provided for @cancel_connection_87feaa.
  ///
  /// In zh, this message translates to:
  /// **'取消连接'**
  String get cancel_connection_87feaa;

  /// No description provided for @only_selected_apps_use_the_proxy_5d25e8.
  ///
  /// In zh, this message translates to:
  /// **'只有所选应用经过代理'**
  String get only_selected_apps_use_the_proxy_5d25e8;

  /// No description provided for @sync_conflict_541ec2.
  ///
  /// In zh, this message translates to:
  /// **'同步冲突'**
  String get sync_conflict_541ec2;

  /// No description provided for @name_4f8e99.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get name_4f8e99;

  /// No description provided for @name_17ba4d.
  ///
  /// In zh, this message translates to:
  /// **'名称排序'**
  String get name_17ba4d;

  /// No description provided for @name_optional_34306c.
  ///
  /// In zh, this message translates to:
  /// **'名称（可选）'**
  String get name_optional_34306c;

  /// No description provided for @name_arg0_0e4fd6.
  ///
  /// In zh, this message translates to:
  /// **'名称：{arg0}\n'**
  String name_arg0_0e4fd6(String arg0);

  /// No description provided for @background_162438.
  ///
  /// In zh, this message translates to:
  /// **'后台'**
  String get background_162438;

  /// No description provided for @low_memory_9a3165.
  ///
  /// In zh, this message translates to:
  /// **'后台释放'**
  String get low_memory_9a3165;

  /// No description provided for @release_ui_in_background_3b681c.
  ///
  /// In zh, this message translates to:
  /// **'后台释放界面进程'**
  String get release_ui_in_background_3b681c;

  /// No description provided for @suffix_d4528a.
  ///
  /// In zh, this message translates to:
  /// **'后缀'**
  String get suffix_d4528a;

  /// No description provided for @launch_1cac54.
  ///
  /// In zh, this message translates to:
  /// **'启动'**
  String get launch_1cac54;

  /// No description provided for @snapshots_are_created_at_launch_12_h_78889e.
  ///
  /// In zh, this message translates to:
  /// **'启动时自动创建快照（12 小时间隔），恢复配置前也会自动保存一份。'**
  String get snapshots_are_created_at_launch_12_h_78889e;

  /// No description provided for @connect_on_launch_a3e99d.
  ///
  /// In zh, this message translates to:
  /// **'启动时自动连接'**
  String get connect_on_launch_a3e99d;

  /// No description provided for @launch_455902.
  ///
  /// In zh, this message translates to:
  /// **'启动连接'**
  String get launch_455902;

  /// No description provided for @enable_binary_rule_set_matching_15e6b3.
  ///
  /// In zh, this message translates to:
  /// **'启用二进制规则集匹配'**
  String get enable_binary_rule_set_matching_15e6b3;

  /// No description provided for @enable_subscription_bb4ec5.
  ///
  /// In zh, this message translates to:
  /// **'启用订阅'**
  String get enable_subscription_bb4ec5;

  /// No description provided for @brand_accent_bb0311.
  ///
  /// In zh, this message translates to:
  /// **'品牌强调色'**
  String get brand_accent_bb0311;

  /// No description provided for @scan_from_routa_home_to_import_d9dc69.
  ///
  /// In zh, this message translates to:
  /// **'在 Routa 首页点「扫码」即可导入'**
  String get scan_from_routa_home_to_import_d9dc69;

  /// No description provided for @add_the_routa_tile_in_quick_settings_b3fd8b.
  ///
  /// In zh, this message translates to:
  /// **'在系统下拉快捷设置中添加 Routa 磁贴，一键连接或断开'**
  String get add_the_routa_tile_in_quick_settings_b3fd8b;

  /// No description provided for @region_arg0_2100eb.
  ///
  /// In zh, this message translates to:
  /// **'地区 · {arg0}'**
  String region_arg0_2100eb(String arg0);

  /// No description provided for @regions_02db31.
  ///
  /// In zh, this message translates to:
  /// **'地区分组'**
  String get regions_02db31;

  /// No description provided for @invalid_url_enter_an_http_s_address_5c32eb.
  ///
  /// In zh, this message translates to:
  /// **'地址无效，请输入 http(s) 地址'**
  String get invalid_url_enter_an_http_s_address_5c32eb;

  /// No description provided for @scene_30372c.
  ///
  /// In zh, this message translates to:
  /// **'场景'**
  String get scene_30372c;

  /// No description provided for @scenes_arg0_arg1_f1ce1b.
  ///
  /// In zh, this message translates to:
  /// **'场景 ({arg0}/{arg1})'**
  String scenes_arg0_arg1_f1ce1b(String arg0, String arg1);

  /// No description provided for @scene_name_f302ac.
  ///
  /// In zh, this message translates to:
  /// **'场景名称'**
  String get scene_name_f302ac;

  /// No description provided for @domain_31bb50.
  ///
  /// In zh, this message translates to:
  /// **'域名'**
  String get domain_31bb50;

  /// No description provided for @domain_ip_6a33c4.
  ///
  /// In zh, this message translates to:
  /// **'域名与 IP'**
  String get domain_ip_6a33c4;

  /// No description provided for @keywords_cannot_contain_spaces_or_ff4c27.
  ///
  /// In zh, this message translates to:
  /// **'域名关键词不能包含空格或 / : ? # @'**
  String get keywords_cannot_contain_spaces_or_ff4c27;

  /// No description provided for @invalid_domain_regular_expression_55bb8f.
  ///
  /// In zh, this message translates to:
  /// **'域名正则表达式无效'**
  String get invalid_domain_regular_expression_55bb8f;

  /// No description provided for @dns_lookup_failed_check_network_or_d_fed1e7.
  ///
  /// In zh, this message translates to:
  /// **'域名解析失败，请检查网络连接或更换 DNS 预设。'**
  String get dns_lookup_failed_check_network_or_d_fed1e7;

  /// No description provided for @working_dde1d8.
  ///
  /// In zh, this message translates to:
  /// **'处理中…'**
  String get working_dde1d8;

  /// No description provided for @backup_sync_7d97f4.
  ///
  /// In zh, this message translates to:
  /// **'备份与同步'**
  String get backup_sync_7d97f4;

  /// No description provided for @backups_strip_the_tailscale_auth_key_53e010.
  ///
  /// In zh, this message translates to:
  /// **'备份会自动剔除 Tailscale Auth Key 与 WebDAV 密码，只保留在本机。'**
  String get backups_strip_the_tailscale_auth_key_53e010;

  /// No description provided for @backup_content_is_invalid_or_corrupt_4db39e.
  ///
  /// In zh, this message translates to:
  /// **'备份内容无效或已损坏'**
  String get backup_content_is_invalid_or_corrupt_4db39e;

  /// No description provided for @backup_file_exceeds_the_size_limit_b1a97a.
  ///
  /// In zh, this message translates to:
  /// **'备份文件超过大小限制'**
  String get backup_file_exceeds_the_size_limit_b1a97a;

  /// No description provided for @invalid_backup_arg0_da7274.
  ///
  /// In zh, this message translates to:
  /// **'备份解析失败：{arg0}'**
  String invalid_backup_arg0_da7274(String arg0);

  /// No description provided for @note_optional_86142b.
  ///
  /// In zh, this message translates to:
  /// **'备注（可选）'**
  String get note_optional_86142b;

  /// No description provided for @copy_77a3d4.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get copy_77a3d4;

  /// No description provided for @copy_ip_623850.
  ///
  /// In zh, this message translates to:
  /// **'复制 IP'**
  String get copy_ip_623850;

  /// No description provided for @copy_51c518.
  ///
  /// In zh, this message translates to:
  /// **'复制内容'**
  String get copy_51c518;

  /// No description provided for @copy_link_efe73a.
  ///
  /// In zh, this message translates to:
  /// **'复制分享链接'**
  String get copy_link_efe73a;

  /// No description provided for @copy_server_cdd0d9.
  ///
  /// In zh, this message translates to:
  /// **'复制服务器'**
  String get copy_server_cdd0d9;

  /// No description provided for @copy_name_3c5cba.
  ///
  /// In zh, this message translates to:
  /// **'复制节点名称'**
  String get copy_name_3c5cba;

  /// No description provided for @copy_url_f83f1f.
  ///
  /// In zh, this message translates to:
  /// **'复制订阅链接'**
  String get copy_url_f83f1f;

  /// No description provided for @copy_link_23ece7.
  ///
  /// In zh, this message translates to:
  /// **'复制链接'**
  String get copy_link_23ece7;

  /// No description provided for @appearance_ba689f.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get appearance_ba689f;

  /// No description provided for @appearance_language_298fc3.
  ///
  /// In zh, this message translates to:
  /// **'外观与语言'**
  String get appearance_language_298fc3;

  /// No description provided for @failed_ac788a.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get failed_ac788a;

  /// No description provided for @always_proxy_b3f2ca.
  ///
  /// In zh, this message translates to:
  /// **'始终代理'**
  String get always_proxy_b3f2ca;

  /// No description provided for @always_reject_9c6bca.
  ///
  /// In zh, this message translates to:
  /// **'始终拦截'**
  String get always_reject_9c6bca;

  /// No description provided for @always_direct_efa015.
  ///
  /// In zh, this message translates to:
  /// **'始终直连'**
  String get always_direct_efa015;

  /// No description provided for @install_1dbf28.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get install_1dbf28;

  /// No description provided for @apk_exceeds_size_limit_962d2c.
  ///
  /// In zh, this message translates to:
  /// **'安装包体积超过上限'**
  String get apk_exceeds_size_limit_962d2c;

  /// No description provided for @apk_package_name_does_not_match_c20ba6.
  ///
  /// In zh, this message translates to:
  /// **'安装包包名不一致，无法安装'**
  String get apk_package_name_does_not_match_c20ba6;

  /// No description provided for @apk_file_is_missing_4d1c8c.
  ///
  /// In zh, this message translates to:
  /// **'安装包文件不存在'**
  String get apk_file_is_missing_4d1c8c;

  /// No description provided for @invalid_or_corrupted_apk_2decd1.
  ///
  /// In zh, this message translates to:
  /// **'安装包无效或已损坏'**
  String get invalid_or_corrupted_apk_2decd1;

  /// No description provided for @apk_checksum_mismatch_e6fbb4.
  ///
  /// In zh, this message translates to:
  /// **'安装包校验失败（SHA-256 不一致）'**
  String get apk_checksum_mismatch_e6fbb4;

  /// No description provided for @apk_signature_does_not_match_this_ap_fc7ea8.
  ///
  /// In zh, this message translates to:
  /// **'安装包签名不一致，无法覆盖安装'**
  String get apk_signature_does_not_match_this_ap_fc7ea8;

  /// No description provided for @done_d9887a.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get done_d9887a;

  /// No description provided for @full_policy_ceabbc.
  ///
  /// In zh, this message translates to:
  /// **'完整说明'**
  String get full_policy_ceabbc;

  /// No description provided for @the_complete_policy_lives_in_privacy_087693.
  ///
  /// In zh, this message translates to:
  /// **'完整隐私说明见项目根目录 PRIVACY.md，会随版本同步更新。'**
  String get the_complete_policy_lives_in_privacy_087693;

  /// No description provided for @live_activity_491de4.
  ///
  /// In zh, this message translates to:
  /// **'实时活动'**
  String get live_activity_491de4;

  /// No description provided for @live_traffic_title_2f8a1c.
  ///
  /// In zh, this message translates to:
  /// **'实时流量'**
  String get live_traffic_title_2f8a1c;

  /// No description provided for @network_detection_title_7b3d4e.
  ///
  /// In zh, this message translates to:
  /// **'网络检测'**
  String get network_detection_title_7b3d4e;

  /// No description provided for @memory_info_title_9c1e2d.
  ///
  /// In zh, this message translates to:
  /// **'内存信息'**
  String get memory_info_title_9c1e2d;

  /// No description provided for @speed_6465b2.
  ///
  /// In zh, this message translates to:
  /// **'实时速率'**
  String get speed_6465b2;

  /// No description provided for @password_35f7ff.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get password_35f7ff;

  /// No description provided for @password_stored_locally_only_2a4b62.
  ///
  /// In zh, this message translates to:
  /// **'密码（仅保存在本机）'**
  String get password_stored_locally_only_2a4b62;

  /// No description provided for @point_at_a_subscription_or_node_qr_c_aea5b4.
  ///
  /// In zh, this message translates to:
  /// **'对准订阅二维码或节点分享二维码'**
  String get point_at_a_subscription_or_node_qr_c_aea5b4;

  /// No description provided for @the_other_device_fetched_the_backup_0d19c8.
  ///
  /// In zh, this message translates to:
  /// **'对方已获取备份，等待其确认恢复。'**
  String get the_other_device_fetched_the_backup_0d19c8;

  /// No description provided for @import_2b96bb.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get import_2b96bb;

  /// No description provided for @imported_arg0_0b8e4d.
  ///
  /// In zh, this message translates to:
  /// **'导入 {arg0}'**
  String imported_arg0_0b8e4d(String arg0);

  /// No description provided for @import_backup_c0012e.
  ///
  /// In zh, this message translates to:
  /// **'导入备份'**
  String get import_backup_c0012e;

  /// No description provided for @paste_backup_json_37292c.
  ///
  /// In zh, this message translates to:
  /// **'导入备份文本'**
  String get paste_backup_json_37292c;

  /// No description provided for @import_nodes_config_c8cc1e.
  ///
  /// In zh, this message translates to:
  /// **'导入节点 / 配置'**
  String get import_nodes_config_c8cc1e;

  /// No description provided for @import_736c01.
  ///
  /// In zh, this message translates to:
  /// **'导入订阅'**
  String get import_736c01;

  /// No description provided for @import_subscription_9644e0.
  ///
  /// In zh, this message translates to:
  /// **'导入订阅'**
  String get import_subscription_9644e0;

  /// No description provided for @import_a_subscription_to_switch_line_0c05af.
  ///
  /// In zh, this message translates to:
  /// **'导入订阅后即可快速切换线路'**
  String get import_a_subscription_to_switch_line_0c05af;

  /// No description provided for @import_a_subscription_to_bind_region_8d3924.
  ///
  /// In zh, this message translates to:
  /// **'导入订阅后即可绑定地区分组或具体节点。'**
  String get import_a_subscription_to_bind_region_8d3924;

  /// No description provided for @import_a_subscription_or_create_a_gr_0fab7b.
  ///
  /// In zh, this message translates to:
  /// **'导入订阅或创建自定义节点组'**
  String get import_a_subscription_or_create_a_gr_0fab7b;

  /// No description provided for @export_5391de.
  ///
  /// In zh, this message translates to:
  /// **'导出'**
  String get export_5391de;

  /// No description provided for @export_backup_1b0b8d.
  ///
  /// In zh, this message translates to:
  /// **'导出备份'**
  String get export_backup_1b0b8d;

  /// No description provided for @export_failed_arg0_1d063b.
  ///
  /// In zh, this message translates to:
  /// **'导出失败：{arg0}'**
  String export_failed_arg0_1d063b(String arg0);

  /// No description provided for @export_logs_2b7388.
  ///
  /// In zh, this message translates to:
  /// **'导出日志'**
  String get export_logs_2b7388;

  /// No description provided for @exported_arg0_cd26e1.
  ///
  /// In zh, this message translates to:
  /// **'导出时间：{arg0}'**
  String exported_arg0_cd26e1(String arg0);

  /// No description provided for @export_diagnostic_logs_6f68bd.
  ///
  /// In zh, this message translates to:
  /// **'导出诊断日志'**
  String get export_diagnostic_logs_6f68bd;

  /// No description provided for @export_backup_5b5902.
  ///
  /// In zh, this message translates to:
  /// **'导出配置'**
  String get export_backup_5b5902;

  /// No description provided for @arg0_nodes_will_be_removed_98e937.
  ///
  /// In zh, this message translates to:
  /// **'将移除该订阅的 {arg0} 个节点。'**
  String arg0_nodes_will_be_removed_98e937(String arg0);

  /// No description provided for @no_update_feed_url_configured_4150c2.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置更新源地址'**
  String get no_update_feed_url_configured_4150c2;

  /// No description provided for @lan_qr_transfer_52f9ad.
  ///
  /// In zh, this message translates to:
  /// **'局域网 · 二维码互传'**
  String get lan_qr_transfer_52f9ad;

  /// No description provided for @share_over_lan_8cd285.
  ///
  /// In zh, this message translates to:
  /// **'局域网分享配置'**
  String get share_over_lan_8cd285;

  /// No description provided for @uploaded_to_webdav_3c200c.
  ///
  /// In zh, this message translates to:
  /// **'已上传到 WebDAV'**
  String get uploaded_to_webdav_3c200c;

  /// No description provided for @configuration_restored_from_backup_b59ed4.
  ///
  /// In zh, this message translates to:
  /// **'已从备份恢复配置'**
  String get configuration_restored_from_backup_b59ed4;

  /// No description provided for @running_elevated_bundled_wintun_56ed8c.
  ///
  /// In zh, this message translates to:
  /// **'已以管理员运行（内置 Wintun）'**
  String get running_elevated_bundled_wintun_56ed8c;

  /// No description provided for @off_82f37d.
  ///
  /// In zh, this message translates to:
  /// **'已关闭'**
  String get off_82f37d;

  /// No description provided for @disabled_arg0_nodes_6897c5.
  ///
  /// In zh, this message translates to:
  /// **'已关闭 · {arg0} 节点'**
  String disabled_arg0_nodes_6897c5(String arg0);

  /// No description provided for @the_last_200_closed_connections_stay_9698e6.
  ///
  /// In zh, this message translates to:
  /// **'已关闭的连接会保留最近 200 条，可随时补建分流规则'**
  String get the_last_200_closed_connections_stay_9698e6;

  /// No description provided for @off_built_in_apps_are_not_added_auto_512751.
  ///
  /// In zh, this message translates to:
  /// **'已关闭，不会自动加入内置应用'**
  String get off_built_in_apps_are_not_added_auto_512751;

  /// No description provided for @switched_to_arg0_f51780.
  ///
  /// In zh, this message translates to:
  /// **'已切换为{arg0}'**
  String switched_to_arg0_f51780(String arg0);

  /// No description provided for @switched_to_arg0_c1b3ac.
  ///
  /// In zh, this message translates to:
  /// **'已切换到 {arg0}'**
  String switched_to_arg0_c1b3ac(String arg0);

  /// No description provided for @switched_to_this_test_url_ae5b48.
  ///
  /// In zh, this message translates to:
  /// **'已切换到该测速地址'**
  String get switched_to_this_test_url_ae5b48;

  /// No description provided for @local_snapshot_created_48c1ce.
  ///
  /// In zh, this message translates to:
  /// **'已创建本地快照'**
  String get local_snapshot_created_48c1ce;

  /// No description provided for @test_url_removed_1e5db9.
  ///
  /// In zh, this message translates to:
  /// **'已删除测速地址'**
  String get test_url_removed_1e5db9;

  /// No description provided for @custom_rule_set_removed_6f3cab.
  ///
  /// In zh, this message translates to:
  /// **'已删除自定义规则集'**
  String get custom_rule_set_removed_6f3cab;

  /// No description provided for @node_arg0_removed_43274a.
  ///
  /// In zh, this message translates to:
  /// **'已删除节点 {arg0}'**
  String node_arg0_removed_43274a(String arg0);

  /// No description provided for @group_deleted_2baea1.
  ///
  /// In zh, this message translates to:
  /// **'已删除节点组'**
  String get group_deleted_2baea1;

  /// No description provided for @subscription_removed_337f96.
  ///
  /// In zh, this message translates to:
  /// **'已删除订阅'**
  String get subscription_removed_337f96;

  /// No description provided for @added_arg0_built_in_apps_a84583.
  ///
  /// In zh, this message translates to:
  /// **'已加入 {arg0} 个内置应用'**
  String added_arg0_built_in_apps_a84583(String arg0);

  /// No description provided for @all_arg0_installed_built_in_apps_inc_ada648.
  ///
  /// In zh, this message translates to:
  /// **'已加入本机 {arg0} 个内置应用'**
  String all_arg0_installed_built_in_apps_inc_ada648(String arg0);

  /// No description provided for @download_cancelled_54dcd4.
  ///
  /// In zh, this message translates to:
  /// **'已取消下载'**
  String get download_cancelled_54dcd4;

  /// No description provided for @already_in_sync_96c86c.
  ///
  /// In zh, this message translates to:
  /// **'已同步，无需操作'**
  String get already_in_sync_96c86c;

  /// No description provided for @on_b305d5.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get on_b305d5;

  /// No description provided for @copied_arg0_lines_2945ef.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {arg0} 条日志'**
  String copied_arg0_lines_2945ef(String arg0);

  /// No description provided for @copied_arg0_f87cbb.
  ///
  /// In zh, this message translates to:
  /// **'已复制{arg0}'**
  String copied_arg0_f87cbb(String arg0);

  /// No description provided for @exit_ip_copied_eb2e6c.
  ///
  /// In zh, this message translates to:
  /// **'已复制出口 IP'**
  String get exit_ip_copied_eb2e6c;

  /// No description provided for @subscription_link_copied_670600.
  ///
  /// In zh, this message translates to:
  /// **'已复制订阅链接'**
  String get subscription_link_copied_670600;

  /// No description provided for @config_copied_c344b5.
  ///
  /// In zh, this message translates to:
  /// **'已复制配置'**
  String get config_copied_c344b5;

  /// No description provided for @link_copied_8953e8.
  ///
  /// In zh, this message translates to:
  /// **'已复制链接'**
  String get link_copied_8953e8;

  /// No description provided for @imported_arg0_arg1_arg2_nodes_arg3_a_8ca514.
  ///
  /// In zh, this message translates to:
  /// **'已导入「{arg0}」· {arg1} · {arg2} 个节点{arg3}{arg4}'**
  String imported_arg0_arg1_arg2_nodes_arg3_a_8ca514(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
    String arg4,
  );

  /// No description provided for @backup_exported_07a4df.
  ///
  /// In zh, this message translates to:
  /// **'已导出备份'**
  String get backup_exported_07a4df;

  /// No description provided for @diagnostic_logs_exported_e279d0.
  ///
  /// In zh, this message translates to:
  /// **'已导出诊断日志'**
  String get diagnostic_logs_exported_e279d0;

  /// No description provided for @exported_arg0_4e2a01.
  ///
  /// In zh, this message translates to:
  /// **'已导出：{arg0}'**
  String exported_arg0_4e2a01(String arg0);

  /// No description provided for @added_arg0_to_arg1_502fe6.
  ///
  /// In zh, this message translates to:
  /// **'已将 {arg0} 归入「{arg1}」'**
  String added_arg0_to_arg1_502fe6(String arg0, String arg1);

  /// No description provided for @core_detected_arg0_dbf512.
  ///
  /// In zh, this message translates to:
  /// **'已找到内核 {arg0}'**
  String core_detected_arg0_dbf512(String arg0);

  /// No description provided for @created_group_arg0_a12e6e.
  ///
  /// In zh, this message translates to:
  /// **'已新建节点组「{arg0}」'**
  String created_group_arg0_a12e6e(String arg0);

  /// No description provided for @you_are_up_to_date_e063c4.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get you_are_up_to_date_e063c4;

  /// No description provided for @refresh_paused_the_list_is_frozen_15f48b.
  ///
  /// In zh, this message translates to:
  /// **'已暂停刷新，列表不会自动变化'**
  String get refresh_paused_the_list_is_frozen_15f48b;

  /// No description provided for @updated_arg0_subscriptions_6d5a50.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {arg0} 个订阅'**
  String updated_arg0_subscriptions_6d5a50(String arg0);

  /// No description provided for @updated_arg0_arg1_nodes_951851.
  ///
  /// In zh, this message translates to:
  /// **'已更新「{arg0}」· {arg1} 个节点'**
  String updated_arg0_arg1_nodes_951851(String arg0, String arg1);

  /// No description provided for @node_arg0_updated_8676cb.
  ///
  /// In zh, this message translates to:
  /// **'已更新节点 {arg0}'**
  String node_arg0_updated_8676cb(String arg0);

  /// No description provided for @updated_group_arg0_9601e6.
  ///
  /// In zh, this message translates to:
  /// **'已更新节点组「{arg0}」'**
  String updated_group_arg0_9601e6(String arg0);

  /// No description provided for @added_arg0_arg1_arg2_nodes_arg3_b4d7c1.
  ///
  /// In zh, this message translates to:
  /// **'已添加「{arg0}」· {arg1} · {arg2} 个节点{arg3}'**
  String added_arg0_arg1_arg2_nodes_arg3_b4d7c1(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  );

  /// No description provided for @test_url_added_and_selected_99c8ff.
  ///
  /// In zh, this message translates to:
  /// **'已添加并启用测速地址'**
  String get test_url_added_and_selected_99c8ff;

  /// No description provided for @node_arg0_added_5c8f2f.
  ///
  /// In zh, this message translates to:
  /// **'已添加节点 {arg0}'**
  String node_arg0_added_5c8f2f(String arg0);

  /// No description provided for @rule_added_arg0_arg1_252f6b.
  ///
  /// In zh, this message translates to:
  /// **'已添加规则：{arg0} → {arg1}'**
  String rule_added_arg0_arg1_252f6b(String arg0, String arg1);

  /// No description provided for @cleared_manual_apps_built_in_apps_ke_5165d5.
  ///
  /// In zh, this message translates to:
  /// **'已清除手动选择，保留内置应用'**
  String get cleared_manual_apps_built_in_apps_ke_5165d5;

  /// No description provided for @uploaded_local_configuration_to_the_30836b.
  ///
  /// In zh, this message translates to:
  /// **'已用本地配置覆盖云端'**
  String get uploaded_local_configuration_to_the_30836b;

  /// No description provided for @cached_bf4c60.
  ///
  /// In zh, this message translates to:
  /// **'已缓存'**
  String get cached_bf4c60;

  /// No description provided for @app_rule_set_arg0_arg1_6b7004.
  ///
  /// In zh, this message translates to:
  /// **'已设置应用分流：{arg0} → {arg1}'**
  String app_rule_set_arg0_arg1_6b7004(String arg0, String arg1);

  /// No description provided for @system_installer_launched_tap_reinst_cf44a8.
  ///
  /// In zh, this message translates to:
  /// **'已调起系统安装器。如安装界面未出现，可点击下方重新安装。'**
  String get system_installer_launched_tap_reinst_cf44a8;

  /// No description provided for @demo_data_loaded_ui_and_routing_prev_c36f6e.
  ///
  /// In zh, this message translates to:
  /// **'已载入示例数据：仅用于预览界面与分流，节点不可连接'**
  String get demo_data_loaded_ui_and_routing_prev_c36f6e;

  /// No description provided for @expired_03fd90.
  ///
  /// In zh, this message translates to:
  /// **'已过期'**
  String get expired_03fd90;

  /// No description provided for @connected_863545.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get connected_863545;

  /// No description provided for @connected_for_bee746.
  ///
  /// In zh, this message translates to:
  /// **'已连接时长'**
  String get connected_for_bee746;

  /// No description provided for @selected_c2fef0.
  ///
  /// In zh, this message translates to:
  /// **'已选'**
  String get selected_c2fef0;

  /// No description provided for @arg0_selected_a7b8fc.
  ///
  /// In zh, this message translates to:
  /// **'已选 {arg0}'**
  String arg0_selected_a7b8fc(String arg0);

  /// No description provided for @arg0_apps_selected_4fede6.
  ///
  /// In zh, this message translates to:
  /// **'已选 {arg0} 个应用'**
  String arg0_apps_selected_4fede6(String arg0);

  /// No description provided for @exit_set_arg0_dd4c2a.
  ///
  /// In zh, this message translates to:
  /// **'已选择出口：{arg0}'**
  String exit_set_arg0_dd4c2a(String arg0);

  /// No description provided for @app_724710.
  ///
  /// In zh, this message translates to:
  /// **'应用'**
  String get app_724710;

  /// No description provided for @app_process_rule_runtime_d7799e.
  ///
  /// In zh, this message translates to:
  /// **'应用/进程规则（运行时判定）'**
  String get app_process_rule_runtime_d7799e;

  /// No description provided for @app_rule_9387fa.
  ///
  /// In zh, this message translates to:
  /// **'应用分流'**
  String get app_rule_9387fa;

  /// No description provided for @per_app_177110.
  ///
  /// In zh, this message translates to:
  /// **'应用分流'**
  String get per_app_177110;

  /// No description provided for @per_app_routing_4a659c.
  ///
  /// In zh, this message translates to:
  /// **'应用分流'**
  String get per_app_routing_4a659c;

  /// No description provided for @per_app_rule_791e44.
  ///
  /// In zh, this message translates to:
  /// **'应用分流'**
  String get per_app_rule_791e44;

  /// No description provided for @package_name_585139.
  ///
  /// In zh, this message translates to:
  /// **'应用包名'**
  String get package_name_585139;

  /// No description provided for @app_total_9f590f.
  ///
  /// In zh, this message translates to:
  /// **'应用总内存'**
  String get app_total_9f590f;

  /// No description provided for @app_updates_e08dff.
  ///
  /// In zh, this message translates to:
  /// **'应用更新'**
  String get app_updates_e08dff;

  /// No description provided for @app_process_memory_fa0d39.
  ///
  /// In zh, this message translates to:
  /// **'应用进程内存'**
  String get app_process_memory_fa0d39;

  /// No description provided for @failed_to_apply_config_arg0_03e53f.
  ///
  /// In zh, this message translates to:
  /// **'应用配置失败：{arg0}'**
  String failed_to_apply_config_arg0_03e53f(String arg0);

  /// No description provided for @latency_f72801.
  ///
  /// In zh, this message translates to:
  /// **'延迟升序'**
  String get latency_f72801;

  /// No description provided for @lowest_latency_a84bdf.
  ///
  /// In zh, this message translates to:
  /// **'延迟升序'**
  String get lowest_latency_a84bdf;

  /// No description provided for @launch_at_startup_23aa43.
  ///
  /// In zh, this message translates to:
  /// **'开机自启'**
  String get launch_at_startup_23aa43;

  /// No description provided for @rules_scenes_and_groups_referencing_7cf482.
  ///
  /// In zh, this message translates to:
  /// **'引用了该节点的规则、场景与节点组会自动回退。'**
  String get rules_scenes_and_groups_referencing_7cf482;

  /// No description provided for @references_will_fall_back_to_default_b17145.
  ///
  /// In zh, this message translates to:
  /// **'引用该组的场景与规则将回退至默认代理。'**
  String get references_will_fall_back_to_default_b17145;

  /// No description provided for @scenes_referencing_it_will_be_unboun_4bfa17.
  ///
  /// In zh, this message translates to:
  /// **'引用该规则集的场景将自动解除绑定。'**
  String get scenes_referencing_it_will_be_unboun_4bfa17;

  /// No description provided for @add_to_scene_82a7a9.
  ///
  /// In zh, this message translates to:
  /// **'归入场景'**
  String get add_to_scene_82a7a9;

  /// No description provided for @per_app_routing_requires_android_10_b5fa39.
  ///
  /// In zh, this message translates to:
  /// **'当前 Android 版本不支持应用分流（需要 Android 10+）'**
  String get per_app_routing_requires_android_10_b5fa39;

  /// No description provided for @per_app_routing_requires_android_10_7b6446.
  ///
  /// In zh, this message translates to:
  /// **'当前 Android 版本低于 10，内核无法获取应用归属，应用分流规则不会生效。请升级系统或改用域名 / IP 规则。'**
  String get per_app_routing_requires_android_10_7b6446;

  /// No description provided for @current_v_arg0_tap_to_check_245808.
  ///
  /// In zh, this message translates to:
  /// **'当前 v{arg0} · 点按检查'**
  String current_v_arg0_tap_to_check_245808(String arg0);

  /// No description provided for @currently_used_29b40f.
  ///
  /// In zh, this message translates to:
  /// **'当前使用'**
  String get currently_used_29b40f;

  /// No description provided for @exit_56f436.
  ///
  /// In zh, this message translates to:
  /// **'当前出口'**
  String get exit_56f436;

  /// No description provided for @matches_arg0_nodes_right_now_2f9aed.
  ///
  /// In zh, this message translates to:
  /// **'当前匹配到 {arg0} 个节点'**
  String matches_arg0_nodes_right_now_2f9aed(String arg0);

  /// No description provided for @in_app_install_is_not_supported_on_t_f03d3a.
  ///
  /// In zh, this message translates to:
  /// **'当前平台不支持应用内安装'**
  String get in_app_install_is_not_supported_on_t_f03d3a;

  /// No description provided for @high_latency_consider_switching_52281f.
  ///
  /// In zh, this message translates to:
  /// **'当前延迟偏高 · 建议切换'**
  String get high_latency_consider_switching_52281f;

  /// No description provided for @remote_arg0_direct_arg1_1e82fd.
  ///
  /// In zh, this message translates to:
  /// **'当前远程：{arg0} · 直连：{arg1}'**
  String remote_arg0_direct_arg1_1e82fd(String arg0, String arg1);

  /// No description provided for @current_configuration_will_be_replac_70e61c.
  ///
  /// In zh, this message translates to:
  /// **'当前配置将被覆盖。'**
  String get current_configuration_will_be_replac_70e61c;

  /// No description provided for @setup_07762e.
  ///
  /// In zh, this message translates to:
  /// **'待配置'**
  String get setup_07762e;

  /// No description provided for @quick_rule_b3a2a1.
  ///
  /// In zh, this message translates to:
  /// **'快捷分流'**
  String get quick_rule_b3a2a1;

  /// No description provided for @quick_settings_tile_cb1c96.
  ///
  /// In zh, this message translates to:
  /// **'快捷设置磁贴'**
  String get quick_settings_tile_cb1c96;

  /// No description provided for @dismiss_ee052c.
  ///
  /// In zh, this message translates to:
  /// **'忽略'**
  String get dismiss_ee052c;

  /// No description provided for @restore_649524.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get restore_649524;

  /// No description provided for @a_local_snapshot_is_saved_before_res_b96e40.
  ///
  /// In zh, this message translates to:
  /// **'恢复云端前会自动保存一份本地快照。'**
  String get a_local_snapshot_is_saved_before_res_b96e40;

  /// No description provided for @restore_backup_0b7086.
  ///
  /// In zh, this message translates to:
  /// **'恢复备份？'**
  String get restore_backup_0b7086;

  /// No description provided for @restore_lan_backup_160421.
  ///
  /// In zh, this message translates to:
  /// **'恢复局域网的备份？'**
  String get restore_lan_backup_160421;

  /// No description provided for @restore_snapshot_c8eecd.
  ///
  /// In zh, this message translates to:
  /// **'恢复此快照'**
  String get restore_snapshot_c8eecd;

  /// No description provided for @restore_this_snapshot_ccd303.
  ///
  /// In zh, this message translates to:
  /// **'恢复此本地快照？'**
  String get restore_this_snapshot_ccd303;

  /// No description provided for @or_paste_the_share_link_981cfc.
  ///
  /// In zh, this message translates to:
  /// **'或粘贴分享链接'**
  String get or_paste_the_share_link_981cfc;

  /// No description provided for @resolve_all_domains_through_remote_d_fce8f2.
  ///
  /// In zh, this message translates to:
  /// **'所有域名均经远程 DNS 解析，不使用直连 DNS 解析 .cn / 国内域名'**
  String get resolve_all_domains_through_remote_d_fce8f2;

  /// No description provided for @every_app_follows_the_routing_rules_7f5c9e.
  ///
  /// In zh, this message translates to:
  /// **'所有应用遵循当前分流规则'**
  String get every_app_follows_the_routing_rules_7f5c9e;

  /// No description provided for @selected_apps_skip_the_proxy_1c672e.
  ///
  /// In zh, this message translates to:
  /// **'所选应用不经过代理'**
  String get selected_apps_skip_the_proxy_1c672e;

  /// No description provided for @add_node_manually_a7d8f6.
  ///
  /// In zh, this message translates to:
  /// **'手动添加节点'**
  String get add_node_manually_a7d8f6;

  /// No description provided for @restore_by_pasting_json_manually_36a535.
  ///
  /// In zh, this message translates to:
  /// **'手动粘贴 JSON 内容恢复'**
  String get restore_by_pasting_json_manually_36a535;

  /// No description provided for @manual_nodes_6fa609.
  ///
  /// In zh, this message translates to:
  /// **'手动节点'**
  String get manual_nodes_6fa609;

  /// No description provided for @manual_selector_054157.
  ///
  /// In zh, this message translates to:
  /// **'手动选择 (Selector)'**
  String get manual_selector_054157;

  /// No description provided for @open_release_page_f3b68c.
  ///
  /// In zh, this message translates to:
  /// **'打开发布页'**
  String get open_release_page_f3b68c;

  /// No description provided for @connect_automatically_when_the_app_o_4ef19f.
  ///
  /// In zh, this message translates to:
  /// **'打开应用后自动建立连接'**
  String get connect_automatically_when_the_app_o_4ef19f;

  /// No description provided for @extended_network_tailscale_91df20.
  ///
  /// In zh, this message translates to:
  /// **'扩展网络 · Tailscale'**
  String get extended_network_tailscale_91df20;

  /// No description provided for @scan_qr_code_d1f5f2.
  ///
  /// In zh, this message translates to:
  /// **'扫描二维码'**
  String get scan_qr_code_d1f5f2;

  /// No description provided for @qr_scan_c8f4b9.
  ///
  /// In zh, this message translates to:
  /// **'扫码'**
  String get qr_scan_c8f4b9;

  /// No description provided for @share_node_9006dd.
  ///
  /// In zh, this message translates to:
  /// **'扫码分享节点'**
  String get share_node_9006dd;

  /// No description provided for @scan_qr_d88d71.
  ///
  /// In zh, this message translates to:
  /// **'扫码导入'**
  String get scan_qr_d88d71;

  /// No description provided for @scan_to_import_5cc38b.
  ///
  /// In zh, this message translates to:
  /// **'扫码导入'**
  String get scan_to_import_5cc38b;

  /// No description provided for @qr_scanning_is_android_only_for_now_f0108a.
  ///
  /// In zh, this message translates to:
  /// **'扫码导入当前仅支持 Android'**
  String get qr_scanning_is_android_only_for_now_f0108a;

  /// No description provided for @fetch_settings_optional_a3c5f7.
  ///
  /// In zh, this message translates to:
  /// **'抓取设置（可选）'**
  String get fetch_settings_optional_a3c5f7;

  /// No description provided for @reject_a0c538.
  ///
  /// In zh, this message translates to:
  /// **'拦截'**
  String get reject_a0c538;

  /// No description provided for @specific_node_21ea45.
  ///
  /// In zh, this message translates to:
  /// **'指定节点'**
  String get specific_node_21ea45;

  /// No description provided for @specific_node_arg0_bcd62f.
  ///
  /// In zh, this message translates to:
  /// **'指定节点 ({arg0})'**
  String specific_node_arg0_bcd62f(String arg0);

  /// No description provided for @include_regions_dynamically_2dcc6a.
  ///
  /// In zh, this message translates to:
  /// **'按地区自动纳入'**
  String get include_regions_dynamically_2dcc6a;

  /// No description provided for @per_app_rule_arg0_be2b52.
  ///
  /// In zh, this message translates to:
  /// **'按应用分流：{arg0}…'**
  String per_app_rule_arg0_be2b52(String arg0);

  /// No description provided for @sort_baa3d0.
  ///
  /// In zh, this message translates to:
  /// **'排序方式'**
  String get sort_baa3d0;

  /// No description provided for @accept_routes_b1dc0f.
  ///
  /// In zh, this message translates to:
  /// **'接受子网路由'**
  String get accept_routes_b1dc0f;

  /// No description provided for @accept_subnet_routes_advertised_by_t_58c387.
  ///
  /// In zh, this message translates to:
  /// **'接受尾网其他节点广播的子网路由'**
  String get accept_subnet_routes_advertised_by_t_58c387;

  /// No description provided for @notes_099295.
  ///
  /// In zh, this message translates to:
  /// **'提示'**
  String get notes_099295;

  /// No description provided for @search_installed_app_or_package_58beb1.
  ///
  /// In zh, this message translates to:
  /// **'搜索已安装应用或包名'**
  String get search_installed_app_or_package_58beb1;

  /// No description provided for @search_apps_6039dc.
  ///
  /// In zh, this message translates to:
  /// **'搜索应用'**
  String get search_apps_6039dc;

  /// No description provided for @search_logs_318d0b.
  ///
  /// In zh, this message translates to:
  /// **'搜索日志'**
  String get search_logs_318d0b;

  /// No description provided for @search_nodes_regions_groups_83e2e9.
  ///
  /// In zh, this message translates to:
  /// **'搜索节点 / 地区 / 节点组'**
  String get search_nodes_regions_groups_83e2e9;

  /// No description provided for @search_node_server_protocol_559633.
  ///
  /// In zh, this message translates to:
  /// **'搜索节点名称 / 服务器 / 协议'**
  String get search_node_server_protocol_559633;

  /// No description provided for @search_subscriptions_groups_nodes_eecbc5.
  ///
  /// In zh, this message translates to:
  /// **'搜索订阅 / 节点组 / 节点'**
  String get search_subscriptions_groups_nodes_eecbc5;

  /// No description provided for @base64_sing_box_clash_provider_vless_0e3edf.
  ///
  /// In zh, this message translates to:
  /// **'支持 Base64 · sing-box · Clash · Provider · VLESS · TUIC 等'**
  String get base64_sing_box_clash_provider_vless_0e3edf;

  /// No description provided for @any_remote_binary_srs_rule_set_it_wi_fba32f.
  ///
  /// In zh, this message translates to:
  /// **'支持任意远程二进制 .srs 规则集，添加后自动下载并可绑定到场景。'**
  String get any_remote_binary_srs_rule_set_it_wi_fba32f;

  /// No description provided for @failover_fallback_8af2dc.
  ///
  /// In zh, this message translates to:
  /// **'故障转移 (Fallback)'**
  String get failover_fallback_8af2dc;

  /// No description provided for @data_updates_33d8ba.
  ///
  /// In zh, this message translates to:
  /// **'数据与更新'**
  String get data_updates_33d8ba;

  /// No description provided for @file_858dbb.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get file_858dbb;

  /// No description provided for @the_selected_file_is_empty_23576a.
  ///
  /// In zh, this message translates to:
  /// **'文件内容为空'**
  String get the_selected_file_is_empty_23576a;

  /// No description provided for @backup_files_52a0a3.
  ///
  /// In zh, this message translates to:
  /// **'文件备份'**
  String get backup_files_52a0a3;

  /// No description provided for @close_d3c4e4.
  ///
  /// In zh, this message translates to:
  /// **'断开'**
  String get close_d3c4e4;

  /// No description provided for @disconnecting_539b35.
  ///
  /// In zh, this message translates to:
  /// **'断开中…'**
  String get disconnecting_539b35;

  /// No description provided for @stopping_19f98f.
  ///
  /// In zh, this message translates to:
  /// **'断开中…'**
  String get stopping_19f98f;

  /// No description provided for @close_all_32d073.
  ///
  /// In zh, this message translates to:
  /// **'断开全部'**
  String get close_all_32d073;

  /// No description provided for @disconnect_58cb3b.
  ///
  /// In zh, this message translates to:
  /// **'断开连接'**
  String get disconnect_58cb3b;

  /// No description provided for @new_1b7a56.
  ///
  /// In zh, this message translates to:
  /// **'新建'**
  String get new_1b7a56;

  /// No description provided for @new_scene_f0d5e0.
  ///
  /// In zh, this message translates to:
  /// **'新建场景卡片'**
  String get new_scene_f0d5e0;

  /// No description provided for @new_scene_card_266840.
  ///
  /// In zh, this message translates to:
  /// **'新建场景卡片'**
  String get new_scene_card_266840;

  /// No description provided for @new_app_rule_d74fa5.
  ///
  /// In zh, this message translates to:
  /// **'新建应用分流'**
  String get new_app_rule_d74fa5;

  /// No description provided for @new_custom_node_group_3449ef.
  ///
  /// In zh, this message translates to:
  /// **'新建自定义节点组'**
  String get new_custom_node_group_3449ef;

  /// No description provided for @new_rule_1b0ced.
  ///
  /// In zh, this message translates to:
  /// **'新建自定义规则'**
  String get new_rule_1b0ced;

  /// No description provided for @new_group_517627.
  ///
  /// In zh, this message translates to:
  /// **'新建节点组'**
  String get new_group_517627;

  /// No description provided for @no_matching_history_f2110f.
  ///
  /// In zh, this message translates to:
  /// **'无匹配历史'**
  String get no_matching_history_f2110f;

  /// No description provided for @no_matching_nodes_517f49.
  ///
  /// In zh, this message translates to:
  /// **'无匹配节点'**
  String get no_matching_nodes_517f49;

  /// No description provided for @no_matches_2fdc89.
  ///
  /// In zh, this message translates to:
  /// **'无匹配连接'**
  String get no_matches_2fdc89;

  /// No description provided for @unable_to_open_camera_check_camera_p_6f98db.
  ///
  /// In zh, this message translates to:
  /// **'无法打开相机，请检查相机权限'**
  String get unable_to_open_camera_check_camera_p_6f98db;

  /// No description provided for @unable_to_open_system_vpn_settings_a4fa6c.
  ///
  /// In zh, this message translates to:
  /// **'无法打开系统 VPN 设置'**
  String get unable_to_open_system_vpn_settings_a4fa6c;

  /// No description provided for @app_storage_is_unavailable_3f4f15.
  ///
  /// In zh, this message translates to:
  /// **'无法访问应用存储目录'**
  String get app_storage_is_unavailable_3f4f15;

  /// No description provided for @could_not_launch_the_system_installe_68cd72.
  ///
  /// In zh, this message translates to:
  /// **'无法调起系统安装器'**
  String get could_not_launch_the_system_installe_68cd72;

  /// No description provided for @no_account_no_telemetry_no_ads_b23199.
  ///
  /// In zh, this message translates to:
  /// **'无账号 · 无遥测 · 无广告'**
  String get no_account_no_telemetry_no_ads_b23199;

  /// No description provided for @no_telemetry_local_only_data_permiss_769d76.
  ///
  /// In zh, this message translates to:
  /// **'无遥测 · 数据仅保存在本机 · 权限用途'**
  String get no_telemetry_local_only_data_permiss_769d76;

  /// No description provided for @no_telemetry_stored_on_your_device_730dd8.
  ///
  /// In zh, this message translates to:
  /// **'无遥测 · 配置仅保存在本机'**
  String get no_telemetry_stored_on_your_device_730dd8;

  /// No description provided for @logs_arg0_d726dd.
  ///
  /// In zh, this message translates to:
  /// **'日志 ({arg0})'**
  String logs_arg0_d726dd(String arg0);

  /// No description provided for @newest_wins_87bb58.
  ///
  /// In zh, this message translates to:
  /// **'时间戳优先'**
  String get newest_wins_87bb58;

  /// No description provided for @show_routa_3e4c96.
  ///
  /// In zh, this message translates to:
  /// **'显示主窗口'**
  String get show_routa_3e4c96;

  /// No description provided for @show_ip_526b27.
  ///
  /// In zh, this message translates to:
  /// **'显示完整 IP'**
  String get show_ip_526b27;

  /// No description provided for @show_more_arg0_left_e9ba35.
  ///
  /// In zh, this message translates to:
  /// **'显示更多（剩余 {arg0} 个）'**
  String show_more_arg0_left_e9ba35(String arg0);

  /// No description provided for @show_system_apps_10143a.
  ///
  /// In zh, this message translates to:
  /// **'显示系统应用'**
  String get show_system_apps_10143a;

  /// No description provided for @smart_sync_3424a9.
  ///
  /// In zh, this message translates to:
  /// **'智能同步'**
  String get smart_sync_3424a9;

  /// No description provided for @pause_298b17.
  ///
  /// In zh, this message translates to:
  /// **'暂停刷新'**
  String get pause_298b17;

  /// No description provided for @no_matching_nodes_82d315.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配节点，点击右上角编辑添加'**
  String get no_matching_nodes_82d315;

  /// No description provided for @no_connection_history_1ca47c.
  ///
  /// In zh, this message translates to:
  /// **'暂无历史连接'**
  String get no_connection_history_1ca47c;

  /// No description provided for @no_nodes_yet_b3a39c.
  ///
  /// In zh, this message translates to:
  /// **'暂无可切换节点'**
  String get no_nodes_yet_b3a39c;

  /// No description provided for @no_logs_a7a14b.
  ///
  /// In zh, this message translates to:
  /// **'暂无日志'**
  String get no_logs_a7a14b;

  /// No description provided for @no_release_notes_provided_d7b40a.
  ///
  /// In zh, this message translates to:
  /// **'暂无更新说明'**
  String get no_release_notes_provided_d7b40a;

  /// No description provided for @no_local_snapshots_yet_c90aaa.
  ///
  /// In zh, this message translates to:
  /// **'暂无本地快照'**
  String get no_local_snapshots_yet_c90aaa;

  /// No description provided for @no_connections_405d1f.
  ///
  /// In zh, this message translates to:
  /// **'暂无活跃连接'**
  String get no_connections_405d1f;

  /// No description provided for @no_custom_rules_4f8bee.
  ///
  /// In zh, this message translates to:
  /// **'暂无自定义规则'**
  String get no_custom_rules_4f8bee;

  /// No description provided for @no_subscriptions_f47d03.
  ///
  /// In zh, this message translates to:
  /// **'暂无订阅'**
  String get no_subscriptions_f47d03;

  /// No description provided for @more_596bbd.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get more_596bbd;

  /// No description provided for @update_7b0944.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get update_7b0944;

  /// No description provided for @updates_about_f96fc3.
  ///
  /// In zh, this message translates to:
  /// **'更新与关于'**
  String get updates_about_f96fc3;

  /// No description provided for @update_all_subscriptions_a37e3b.
  ///
  /// In zh, this message translates to:
  /// **'更新全部订阅'**
  String get update_all_subscriptions_a37e3b;

  /// No description provided for @update_failed_arg0_c53be5.
  ///
  /// In zh, this message translates to:
  /// **'更新失败：{arg0}'**
  String update_failed_arg0_c53be5(String arg0);

  /// No description provided for @update_failed_no_supported_nodes_18e4a8.
  ///
  /// In zh, this message translates to:
  /// **'更新失败：订阅中没有可用节点'**
  String get update_failed_no_supported_nodes_18e4a8;

  /// No description provided for @updated_arg0_failed_arg1_b7d60b.
  ///
  /// In zh, this message translates to:
  /// **'更新完成：成功 {arg0}，失败 {arg1}'**
  String updated_arg0_failed_arg1_b7d60b(String arg0, String arg1);

  /// No description provided for @update_feed_response_too_large_d75862.
  ///
  /// In zh, this message translates to:
  /// **'更新源响应过大'**
  String get update_feed_response_too_large_d75862;

  /// No description provided for @update_feed_url_16d122.
  ///
  /// In zh, this message translates to:
  /// **'更新源地址'**
  String get update_feed_url_16d122;

  /// No description provided for @invalid_update_feed_url_2ee9f2.
  ///
  /// In zh, this message translates to:
  /// **'更新源地址无效'**
  String get invalid_update_feed_url_2ee9f2;

  /// No description provided for @update_feed_has_no_version_5844a4.
  ///
  /// In zh, this message translates to:
  /// **'更新源缺少版本信息'**
  String get update_feed_has_no_version_5844a4;

  /// No description provided for @update_feed_returned_http_arg0_33f555.
  ///
  /// In zh, this message translates to:
  /// **'更新源返回 HTTP {arg0}'**
  String update_feed_returned_http_arg0_33f555(String arg0);

  /// No description provided for @update_feed_response_is_invalid_4aaedf.
  ///
  /// In zh, this message translates to:
  /// **'更新源返回的内容无法解析'**
  String get update_feed_response_is_invalid_4aaedf;

  /// No description provided for @update_b10f3f.
  ///
  /// In zh, this message translates to:
  /// **'更新订阅'**
  String get update_b10f3f;

  /// No description provided for @what_s_new_b04d28.
  ///
  /// In zh, this message translates to:
  /// **'更新说明'**
  String get what_s_new_b04d28;

  /// No description provided for @new_v_arg0_21c342.
  ///
  /// In zh, this message translates to:
  /// **'有新版本 v{arg0}'**
  String new_v_arg0_21c342(String arg0);

  /// No description provided for @server_08d0e9.
  ///
  /// In zh, this message translates to:
  /// **'服务器'**
  String get server_08d0e9;

  /// No description provided for @server_8021ae.
  ///
  /// In zh, this message translates to:
  /// **'服务器地址'**
  String get server_8021ae;

  /// No description provided for @server_returned_http_arg0_320c42.
  ///
  /// In zh, this message translates to:
  /// **'服务器返回 HTTP {arg0}'**
  String server_returned_http_arg0_320c42(String arg0);

  /// No description provided for @routa_core_exe_not_found_72720c.
  ///
  /// In zh, this message translates to:
  /// **'未找到内核 routa-core.exe'**
  String get routa_core_exe_not_found_72720c;

  /// No description provided for @core_binary_routa_core_exe_not_found_1ff912.
  ///
  /// In zh, this message translates to:
  /// **'未找到内核文件 routa-core.exe，请检查安装目录或 ROUTA_CORE_PATH。'**
  String get core_binary_routa_core_exe_not_found_1ff912;

  /// No description provided for @vpn_permission_denied_please_approve_06fa2b.
  ///
  /// In zh, this message translates to:
  /// **'未授予 VPN 权限，请在系统弹窗中点击「确定」允许连接。'**
  String get vpn_permission_denied_please_approve_06fa2b;

  /// No description provided for @elevation_cancelled_tun_stays_off_8730ed.
  ///
  /// In zh, this message translates to:
  /// **'未授予管理员权限，已保持关闭'**
  String get elevation_cancelled_tun_stays_off_8730ed;

  /// No description provided for @no_installed_built_in_apps_found_a30bd1.
  ///
  /// In zh, this message translates to:
  /// **'未检测到已安装的内置应用'**
  String get no_installed_built_in_apps_found_a30bd1;

  /// No description provided for @no_subscription_3e830d.
  ///
  /// In zh, this message translates to:
  /// **'未添加订阅'**
  String get no_subscription_3e830d;

  /// No description provided for @unknown_be6df2.
  ///
  /// In zh, this message translates to:
  /// **'未知格式'**
  String get unknown_be6df2;

  /// No description provided for @remote_a0867d.
  ///
  /// In zh, this message translates to:
  /// **'未缓存'**
  String get remote_a0867d;

  /// No description provided for @not_set_e6d99b.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get not_set_e6d99b;

  /// No description provided for @not_set_switch_logs_level_to_info_to_94a1a1.
  ///
  /// In zh, this message translates to:
  /// **'未设置（首次连接需切换日志级别为 Info 查看登录链接）'**
  String get not_set_switch_logs_level_to_info_to_94a1a1;

  /// No description provided for @disconnected_2bdc29.
  ///
  /// In zh, this message translates to:
  /// **'未连接'**
  String get disconnected_2bdc29;

  /// No description provided for @idle_115ad3.
  ///
  /// In zh, this message translates to:
  /// **'未连接'**
  String get idle_115ad3;

  /// No description provided for @not_configured_0ece3a.
  ///
  /// In zh, this message translates to:
  /// **'未配置'**
  String get not_configured_0ece3a;

  /// No description provided for @what_to_do_when_local_and_remote_dif_37a212.
  ///
  /// In zh, this message translates to:
  /// **'本地与云端不一致时如何处理'**
  String get what_to_do_when_local_and_remote_dif_37a212;

  /// No description provided for @local_first_no_usage_data_is_sent_by_335130.
  ///
  /// In zh, this message translates to:
  /// **'本地优先，默认不发送任何使用数据。'**
  String get local_first_no_usage_data_is_sent_by_335130;

  /// No description provided for @local_address_3fbb2d.
  ///
  /// In zh, this message translates to:
  /// **'本地地址 (Address)'**
  String get local_address_3fbb2d;

  /// No description provided for @locally_imported_subscriptions_canno_a2de45.
  ///
  /// In zh, this message translates to:
  /// **'本地导入的订阅无法在线更新'**
  String get locally_imported_subscriptions_canno_a2de45;

  /// No description provided for @this_device_78bcaf.
  ///
  /// In zh, this message translates to:
  /// **'本地当前配置'**
  String get this_device_78bcaf;

  /// No description provided for @local_58cd7c.
  ///
  /// In zh, this message translates to:
  /// **'本地快照'**
  String get local_58cd7c;

  /// No description provided for @local_backup_is_newer_uploaded_to_th_318ce6.
  ///
  /// In zh, this message translates to:
  /// **'本地更新，已上传覆盖云端'**
  String get local_backup_is_newer_uploaded_to_th_318ce6;

  /// No description provided for @local_ports_core_4df8a0.
  ///
  /// In zh, this message translates to:
  /// **'本地端口与内核'**
  String get local_ports_core_4df8a0;

  /// No description provided for @local_port_is_already_in_use_change_dd1d3a.
  ///
  /// In zh, this message translates to:
  /// **'本地端口已被占用，请在「设置 → 混合端口 / Clash API 端口」更换端口后重试。'**
  String get local_port_is_already_in_use_change_dd1d3a;

  /// No description provided for @local_snapshots_db9ca3.
  ///
  /// In zh, this message translates to:
  /// **'本地自动备份'**
  String get local_snapshots_db9ca3;

  /// No description provided for @arg0_installed_arg1_selected_7dc111.
  ///
  /// In zh, this message translates to:
  /// **'本机已安装 {arg0} 个内置应用，已选 {arg1} 个'**
  String arg0_installed_arg1_selected_7dc111(String arg0, String arg1);

  /// No description provided for @session_383bf7.
  ///
  /// In zh, this message translates to:
  /// **'本次流量'**
  String get session_383bf7;

  /// No description provided for @permissions_serve_specific_features_a26a69.
  ///
  /// In zh, this message translates to:
  /// **'权限只用于对应功能'**
  String get permissions_serve_specific_features_a26a69;

  /// No description provided for @source_arg0_63e125.
  ///
  /// In zh, this message translates to:
  /// **'来源：{arg0}\n'**
  String source_arg0_63e125(String arg0);

  /// No description provided for @active_connections_history_and_live_ddb161.
  ///
  /// In zh, this message translates to:
  /// **'查看活跃连接、连接历史与运行日志'**
  String get active_connections_history_and_live_ddb161;

  /// No description provided for @view_config_b01c77.
  ///
  /// In zh, this message translates to:
  /// **'查看配置'**
  String get view_config_b01c77;

  /// No description provided for @validation_failed_4c3da0.
  ///
  /// In zh, this message translates to:
  /// **'校验失败'**
  String get validation_failed_4c3da0;

  /// No description provided for @failed_to_verify_apk_463c26.
  ///
  /// In zh, this message translates to:
  /// **'校验安装包时出错'**
  String get failed_to_verify_apk_463c26;

  /// No description provided for @validation_passed_17ae06.
  ///
  /// In zh, this message translates to:
  /// **'校验通过'**
  String get validation_passed_17ae06;

  /// No description provided for @validate_config_9fad49.
  ///
  /// In zh, this message translates to:
  /// **'校验配置'**
  String get validate_config_9fad49;

  /// No description provided for @invalid_dns_use_https_tls_quic_udp_t_7af525.
  ///
  /// In zh, this message translates to:
  /// **'格式无效：使用 https:// / tls:// / quic:// / udp:// / tcp:// / 纯 IP（可带端口）或 system'**
  String get invalid_dns_use_https_tls_quic_udp_t_7af525;

  /// No description provided for @check_for_updates_e34a4a.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get check_for_updates_e34a4a;

  /// No description provided for @update_check_timed_out_695fde.
  ///
  /// In zh, this message translates to:
  /// **'检查更新超时'**
  String get update_check_timed_out_695fde;

  /// No description provided for @check_whether_the_generated_config_i_a2af8a.
  ///
  /// In zh, this message translates to:
  /// **'检查生成的 sing-box 配置是否可用'**
  String get check_whether_the_generated_config_i_a2af8a;

  /// No description provided for @test_5da0ed.
  ///
  /// In zh, this message translates to:
  /// **'检测'**
  String get test_5da0ed;

  /// No description provided for @check_core_dns_connectivity_exit_ip_9cb18a.
  ///
  /// In zh, this message translates to:
  /// **'检测内核、DNS、连通性、出口 IP 与当前节点延迟'**
  String get check_core_dns_connectivity_exit_ip_9cb18a;

  /// No description provided for @detect_exit_ip_b5fde7.
  ///
  /// In zh, this message translates to:
  /// **'检测出口 IP'**
  String get detect_exit_ip_b5fde7;

  /// No description provided for @checking_exit_ip_7e3f1a.
  ///
  /// In zh, this message translates to:
  /// **'正在检测出口 IP…'**
  String get checking_exit_ip_7e3f1a;

  /// No description provided for @clipboard_subscription_detected_301293.
  ///
  /// In zh, this message translates to:
  /// **'检测到剪贴板订阅 / 节点'**
  String get clipboard_subscription_detected_301293;

  /// No description provided for @mode_980649.
  ///
  /// In zh, this message translates to:
  /// **'模式'**
  String get mode_980649;

  /// No description provided for @regex_4f18ab.
  ///
  /// In zh, this message translates to:
  /// **'正则'**
  String get regex_4f18ab;

  /// No description provided for @downloading_ada843.
  ///
  /// In zh, this message translates to:
  /// **'正在下载…'**
  String get downloading_ada843;

  /// No description provided for @matching_installed_apps_98aaf4.
  ///
  /// In zh, this message translates to:
  /// **'正在匹配已安装应用…'**
  String get matching_installed_apps_98aaf4;

  /// No description provided for @establishing_tunnel_tap_to_cancel_887ba2.
  ///
  /// In zh, this message translates to:
  /// **'正在建立连接，轻触可取消'**
  String get establishing_tunnel_tap_to_cancel_887ba2;

  /// No description provided for @disconnecting_ff2ad0.
  ///
  /// In zh, this message translates to:
  /// **'正在断开…'**
  String get disconnecting_ff2ad0;

  /// No description provided for @closing_tunnel_8ad463.
  ///
  /// In zh, this message translates to:
  /// **'正在断开连接…'**
  String get closing_tunnel_8ad463;

  /// No description provided for @verifying_package_eea0ec.
  ///
  /// In zh, this message translates to:
  /// **'正在校验安装包…'**
  String get verifying_package_eea0ec;

  /// No description provided for @checking_0ce063.
  ///
  /// In zh, this message translates to:
  /// **'正在检查…'**
  String get checking_0ce063;

  /// No description provided for @checking_core_dns_connectivity_and_a_158edb.
  ///
  /// In zh, this message translates to:
  /// **'正在检测内核、DNS、连通性与当前节点…'**
  String get checking_core_dns_connectivity_and_a_158edb;

  /// No description provided for @connecting_765ae9.
  ///
  /// In zh, this message translates to:
  /// **'正在连接…'**
  String get connecting_765ae9;

  /// No description provided for @node_hostname_in_tailnet_c2a24f.
  ///
  /// In zh, this message translates to:
  /// **'此设备在尾网中的名称'**
  String get node_hostname_in_tailnet_c2a24f;

  /// No description provided for @every_12_h_2430f3.
  ///
  /// In zh, this message translates to:
  /// **'每 12 小时'**
  String get every_12_h_2430f3;

  /// No description provided for @every_24_h_9410bf.
  ///
  /// In zh, this message translates to:
  /// **'每 24 小时'**
  String get every_24_h_9410bf;

  /// No description provided for @at_most_once_per_24_h_requires_a_fee_8f4349.
  ///
  /// In zh, this message translates to:
  /// **'每 24 小时最多一次，需先配置更新源'**
  String get at_most_once_per_24_h_requires_a_fee_8f4349;

  /// No description provided for @every_3_days_6952a0.
  ///
  /// In zh, this message translates to:
  /// **'每 3 天'**
  String get every_3_days_6952a0;

  /// No description provided for @every_6_h_ab7a38.
  ///
  /// In zh, this message translates to:
  /// **'每 6 小时'**
  String get every_6_h_ab7a38;

  /// No description provided for @every_arg0_h_128e9c.
  ///
  /// In zh, this message translates to:
  /// **'每 {arg0} 小时'**
  String every_arg0_h_128e9c(String arg0);

  /// No description provided for @ask_me_c43ee0.
  ///
  /// In zh, this message translates to:
  /// **'每次询问'**
  String get ask_me_c43ee0;

  /// No description provided for @no_matching_apps_b81def.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的应用'**
  String get no_matching_apps_b81def;

  /// No description provided for @no_matching_node_or_group_a11519.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的节点或节点组'**
  String get no_matching_node_or_group_a11519;

  /// No description provided for @no_apps_to_show_60b12c.
  ///
  /// In zh, this message translates to:
  /// **'没有可显示的应用'**
  String get no_apps_to_show_60b12c;

  /// No description provided for @no_remote_subscriptions_to_update_7d8fbf.
  ///
  /// In zh, this message translates to:
  /// **'没有可更新的远程订阅'**
  String get no_remote_subscriptions_to_update_7d8fbf;

  /// No description provided for @activity_logs_324fb4.
  ///
  /// In zh, this message translates to:
  /// **'活动与日志'**
  String get activity_logs_324fb4;

  /// No description provided for @active_arg0_d1eafd.
  ///
  /// In zh, this message translates to:
  /// **'活跃 ({arg0})'**
  String active_arg0_d1eafd(String arg0);

  /// No description provided for @connections_eb1cec.
  ///
  /// In zh, this message translates to:
  /// **'活跃连接'**
  String get connections_eb1cec;

  /// No description provided for @light_4bc350.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get light_4bc350;

  /// No description provided for @test_9ef8ea.
  ///
  /// In zh, this message translates to:
  /// **'测延迟'**
  String get test_9ef8ea;

  /// No description provided for @test_delay_0289c8.
  ///
  /// In zh, this message translates to:
  /// **'测延迟'**
  String get test_delay_0289c8;

  /// No description provided for @test_all_node_latencies_c40388.
  ///
  /// In zh, this message translates to:
  /// **'测试全部节点延迟'**
  String get test_all_node_latencies_c40388;

  /// No description provided for @test_88e146.
  ///
  /// In zh, this message translates to:
  /// **'测试连接'**
  String get test_88e146;

  /// No description provided for @ping_23b7f3.
  ///
  /// In zh, this message translates to:
  /// **'测速'**
  String get ping_23b7f3;

  /// No description provided for @testing_9f705e.
  ///
  /// In zh, this message translates to:
  /// **'测速中…'**
  String get testing_9f705e;

  /// No description provided for @test_all_527b74.
  ///
  /// In zh, this message translates to:
  /// **'测速全部'**
  String get test_all_527b74;

  /// No description provided for @latency_test_urls_585712.
  ///
  /// In zh, this message translates to:
  /// **'测速地址'**
  String get latency_test_urls_585712;

  /// No description provided for @test_urls_666aa2.
  ///
  /// In zh, this message translates to:
  /// **'测速地址'**
  String get test_urls_666aa2;

  /// No description provided for @test_auto_select_dns_71ab89.
  ///
  /// In zh, this message translates to:
  /// **'测速并自动选择'**
  String get test_auto_select_dns_71ab89;

  /// No description provided for @measure_tcp_latency_of_presets_and_p_349224.
  ///
  /// In zh, this message translates to:
  /// **'测量预设 DNS 的 TCP 延迟并选择最快；自定义配置保持不变'**
  String get measure_tcp_latency_of_presets_and_p_349224;

  /// No description provided for @dark_be475f.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get dark_be475f;

  /// No description provided for @mixed_port_14ba2a.
  ///
  /// In zh, this message translates to:
  /// **'混合端口'**
  String get mixed_port_14ba2a;

  /// No description provided for @add_22e278.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get add_22e278;

  /// No description provided for @add_url_0f7933.
  ///
  /// In zh, this message translates to:
  /// **'添加地址'**
  String get add_url_0f7933;

  /// No description provided for @add_download_c34429.
  ///
  /// In zh, this message translates to:
  /// **'添加并下载'**
  String get add_download_c34429;

  /// No description provided for @add_test_url_116771.
  ///
  /// In zh, this message translates to:
  /// **'添加测速地址'**
  String get add_test_url_116771;

  /// No description provided for @add_custom_srs_f02afd.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义 .srs'**
  String get add_custom_srs_f02afd;

  /// No description provided for @add_custom_rule_set_8608f1.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义规则集'**
  String get add_custom_rule_set_8608f1;

  /// No description provided for @add_node_d81739.
  ///
  /// In zh, this message translates to:
  /// **'添加节点'**
  String get add_node_d81739;

  /// No description provided for @add_rule_f4d381.
  ///
  /// In zh, this message translates to:
  /// **'添加规则'**
  String get add_rule_f4d381;

  /// No description provided for @rule_match_conditions_3f8a1c.
  ///
  /// In zh, this message translates to:
  /// **'匹配条件'**
  String get rule_match_conditions_3f8a1c;

  /// No description provided for @rule_add_condition_7c2d4e.
  ///
  /// In zh, this message translates to:
  /// **'添加条件'**
  String get rule_add_condition_7c2d4e;

  /// No description provided for @rule_remove_condition_9b1e6f.
  ///
  /// In zh, this message translates to:
  /// **'删除条件'**
  String get rule_remove_condition_9b1e6f;

  /// No description provided for @rule_condition_logic_hint_4d8a2b.
  ///
  /// In zh, this message translates to:
  /// **'不同条件类型需同时满足；同一类型多个值任一满足'**
  String get rule_condition_logic_hint_4d8a2b;

  /// No description provided for @rule_at_least_one_condition_6f3c9d.
  ///
  /// In zh, this message translates to:
  /// **'至少填写一个匹配条件'**
  String get rule_at_least_one_condition_6f3c9d;

  /// No description provided for @rule_legacy_port_condition_2e7b5a.
  ///
  /// In zh, this message translates to:
  /// **'端口（旧规则兼容）'**
  String get rule_legacy_port_condition_2e7b5a;

  /// No description provided for @choose_subscription_or_group_8a4f1c.
  ///
  /// In zh, this message translates to:
  /// **'选择订阅或节点组'**
  String get choose_subscription_or_group_8a4f1c;

  /// No description provided for @subscriptions_section_5c2d9e.
  ///
  /// In zh, this message translates to:
  /// **'订阅'**
  String get subscriptions_section_5c2d9e;

  /// No description provided for @search_subscription_or_group_9d3e1a.
  ///
  /// In zh, this message translates to:
  /// **'搜索订阅 / 节点组'**
  String get search_subscription_or_group_9d3e1a;

  /// No description provided for @add_subscription_6c35d6.
  ///
  /// In zh, this message translates to:
  /// **'添加订阅'**
  String get add_subscription_6c35d6;

  /// No description provided for @clear_ded32a.
  ///
  /// In zh, this message translates to:
  /// **'清空'**
  String get clear_ded32a;

  /// No description provided for @clear_history_04877b.
  ///
  /// In zh, this message translates to:
  /// **'清空历史'**
  String get clear_history_04877b;

  /// No description provided for @clear_ee45e4.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get clear_ee45e4;

  /// No description provided for @clear_f6a352.
  ///
  /// In zh, this message translates to:
  /// **'清除选择'**
  String get clear_f6a352;

  /// No description provided for @change_c6d2f0.
  ///
  /// In zh, this message translates to:
  /// **'点击更换'**
  String get change_c6d2f0;

  /// No description provided for @tap_to_choose_a_node_0f5385.
  ///
  /// In zh, this message translates to:
  /// **'点击选择线路'**
  String get tap_to_choose_a_node_0f5385;

  /// No description provided for @config_validation_failed_open_settin_2e02af.
  ///
  /// In zh, this message translates to:
  /// **'生成的配置未通过内核校验，请点击「设置 → 校验当前配置」查看细节。'**
  String get config_validation_failed_open_settin_2e02af;

  /// No description provided for @use_remote_8bdcbd.
  ///
  /// In zh, this message translates to:
  /// **'用云端恢复'**
  String get use_remote_8bdcbd;

  /// No description provided for @on_the_other_device_use_backup_sync_2514ab.
  ///
  /// In zh, this message translates to:
  /// **'用另一台设备在「备份与同步 → 从另一台设备导入」扫码或粘贴下面的链接：'**
  String get on_the_other_device_use_backup_sync_2514ab;

  /// No description provided for @username_5cc1ad.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get username_5cc1ad;

  /// No description provided for @username_optional_7f6a02.
  ///
  /// In zh, this message translates to:
  /// **'用户名（可留空）'**
  String get username_optional_7f6a02;

  /// No description provided for @keep_local_78e4fd.
  ///
  /// In zh, this message translates to:
  /// **'用本地覆盖云端'**
  String get keep_local_78e4fd;

  /// No description provided for @core_picks_the_lowest_latency_node_0732fc.
  ///
  /// In zh, this message translates to:
  /// **'由内核自动选择延迟最低的节点'**
  String get core_picks_the_lowest_latency_node_0732fc;

  /// No description provided for @interface_automation_62d515.
  ///
  /// In zh, this message translates to:
  /// **'界面与自动化'**
  String get interface_automation_62d515;

  /// No description provided for @language_a5760f.
  ///
  /// In zh, this message translates to:
  /// **'界面语言'**
  String get language_a5760f;

  /// No description provided for @auto_detect_when_empty_58fbb7.
  ///
  /// In zh, this message translates to:
  /// **'留空则自动尝试常见客户端'**
  String get auto_detect_when_empty_58fbb7;

  /// No description provided for @start_minimized_in_tray_on_login_d4e718.
  ///
  /// In zh, this message translates to:
  /// **'登录 Windows 后静默驻留托盘'**
  String get start_minimized_in_tray_on_login_d4e718;

  /// No description provided for @reject_the_connection_edff56.
  ///
  /// In zh, this message translates to:
  /// **'直接拒绝连接'**
  String get reject_the_connection_edff56;

  /// No description provided for @direct_70d485.
  ///
  /// In zh, this message translates to:
  /// **'直连'**
  String get direct_70d485;

  /// No description provided for @direct_dns_0c3215.
  ///
  /// In zh, this message translates to:
  /// **'直连 DNS'**
  String get direct_dns_0c3215;

  /// No description provided for @direct_dns_arg0_arg1_ms_b4c4ea.
  ///
  /// In zh, this message translates to:
  /// **'直连 DNS：{arg0} {arg1} ms'**
  String direct_dns_arg0_arg1_ms_b4c4ea(String arg0, String arg1);

  /// No description provided for @direct_d8d734.
  ///
  /// In zh, this message translates to:
  /// **'直连模式'**
  String get direct_d8d734;

  /// No description provided for @direct_mode_350877.
  ///
  /// In zh, this message translates to:
  /// **'直连模式'**
  String get direct_mode_350877;

  /// No description provided for @an_identical_rule_already_exists_dd2c68.
  ///
  /// In zh, this message translates to:
  /// **'相同规则已存在'**
  String get an_identical_rule_already_exists_dd2c68;

  /// No description provided for @ok_f3ed8c.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get ok_f3ed8c;

  /// No description provided for @confirm_c9299f.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get confirm_c9299f;

  /// No description provided for @demo_5276ee.
  ///
  /// In zh, this message translates to:
  /// **'示例数据'**
  String get demo_5276ee;

  /// No description provided for @demo_data_6a3ff2.
  ///
  /// In zh, this message translates to:
  /// **'示例数据'**
  String get demo_data_6a3ff2;

  /// No description provided for @demo_nodes_offline_e3ba1c.
  ///
  /// In zh, this message translates to:
  /// **'示例节点（离线）'**
  String get demo_nodes_offline_e3ba1c;

  /// No description provided for @demo_subscription_already_exists_b3bf4c.
  ///
  /// In zh, this message translates to:
  /// **'示例订阅已存在'**
  String get demo_subscription_already_exists_b3bf4c;

  /// No description provided for @prevent_apps_from_bypassing_the_vpn_46d686.
  ///
  /// In zh, this message translates to:
  /// **'禁止应用绕过 VPN（strict_route）'**
  String get prevent_apps_from_bypassing_the_vpn_46d686;

  /// No description provided for @private_key_685729.
  ///
  /// In zh, this message translates to:
  /// **'私钥 (Private Key)'**
  String get private_key_685729;

  /// No description provided for @remove_from_bypass_save_4ec2d4.
  ///
  /// In zh, this message translates to:
  /// **'移出黑名单并保存'**
  String get remove_from_bypass_save_4ec2d4;

  /// No description provided for @later_71deea.
  ///
  /// In zh, this message translates to:
  /// **'稍后'**
  String get later_71deea;

  /// No description provided for @snapshot_now_a2fbd8.
  ///
  /// In zh, this message translates to:
  /// **'立即备份'**
  String get snapshot_now_a2fbd8;

  /// No description provided for @port_9c2863.
  ///
  /// In zh, this message translates to:
  /// **'端口'**
  String get port_9c2863;

  /// No description provided for @port_23272b.
  ///
  /// In zh, this message translates to:
  /// **'端口'**
  String get port_23272b;

  /// No description provided for @port_arg0_arg1_0e2691.
  ///
  /// In zh, this message translates to:
  /// **'端口 ({arg0}–{arg1})'**
  String port_arg0_arg1_0e2691(String arg0, String arg1);

  /// No description provided for @port_must_be_443_or_8000_9000_0b3dbe.
  ///
  /// In zh, this message translates to:
  /// **'端口格式应为 443 或 8000:9000'**
  String get port_must_be_443_or_8000_9000_0b3dbe;

  /// No description provided for @port_must_be_1_65535_2dafd9.
  ///
  /// In zh, this message translates to:
  /// **'端口范围为 1–65535'**
  String get port_must_be_1_65535_2dafd9;

  /// No description provided for @waiting_link_is_valid_for_5_minutes_9a8a47.
  ///
  /// In zh, this message translates to:
  /// **'等待连接… 链接 5 分钟内有效且只能使用一次。'**
  String get waiting_link_is_valid_for_5_minutes_9a8a47;

  /// No description provided for @filter_host_rule_node_3548b4.
  ///
  /// In zh, this message translates to:
  /// **'筛选域名 / 规则 / 节点'**
  String get filter_host_rule_node_3548b4;

  /// No description provided for @filter_nodes_or_subscription_5311ca.
  ///
  /// In zh, this message translates to:
  /// **'筛选节点或订阅名'**
  String get filter_nodes_or_subscription_5311ca;

  /// No description provided for @manage_all_nodes_subscriptions_629c6f.
  ///
  /// In zh, this message translates to:
  /// **'管理全部节点与订阅'**
  String get manage_all_nodes_subscriptions_629c6f;

  /// No description provided for @type_645adb.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get type_645adb;

  /// No description provided for @paste_3ac5c3.
  ///
  /// In zh, this message translates to:
  /// **'粘贴'**
  String get paste_3ac5c3;

  /// No description provided for @paste_file_9f4016.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 / 文件'**
  String get paste_file_9f4016;

  /// No description provided for @paste_json_backup_8b8ff1.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 JSON 备份…'**
  String get paste_json_backup_8b8ff1;

  /// No description provided for @paste_a_previously_exported_json_bac_07d022.
  ///
  /// In zh, this message translates to:
  /// **'粘贴之前导出的 JSON 备份内容；恢复前会自动保存当前快照。'**
  String get paste_a_previously_exported_json_bac_07d022;

  /// No description provided for @paste_backup_json_f8a9b4.
  ///
  /// In zh, this message translates to:
  /// **'粘贴备份文本'**
  String get paste_backup_json_f8a9b4;

  /// No description provided for @system_vpn_settings_c75427.
  ///
  /// In zh, this message translates to:
  /// **'系统 VPN 设置'**
  String get system_vpn_settings_c75427;

  /// No description provided for @system_proxy_794ba6.
  ///
  /// In zh, this message translates to:
  /// **'系统代理'**
  String get system_proxy_794ba6;

  /// No description provided for @system_shortcuts_ded496.
  ///
  /// In zh, this message translates to:
  /// **'系统快捷入口'**
  String get system_shortcuts_ded496;

  /// No description provided for @proxies_05d7a6.
  ///
  /// In zh, this message translates to:
  /// **'线路'**
  String get proxies_05d7a6;

  /// No description provided for @arg0_bypassed_dc32e5.
  ///
  /// In zh, this message translates to:
  /// **'绕过 {arg0} 个应用'**
  String arg0_bypassed_dc32e5(String arg0);

  /// No description provided for @bypass_selected_apps_5d5446.
  ///
  /// In zh, this message translates to:
  /// **'绕过所选应用'**
  String get bypass_selected_apps_5d5446;

  /// No description provided for @resume_26df87.
  ///
  /// In zh, this message translates to:
  /// **'继续刷新'**
  String get resume_26df87;

  /// No description provided for @edit_bfb34d.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get edit_bfb34d;

  /// No description provided for @edit_name_url_cf042f.
  ///
  /// In zh, this message translates to:
  /// **'编辑名称与链接'**
  String get edit_name_url_cf042f;

  /// No description provided for @edit_scene_card_26a1f3.
  ///
  /// In zh, this message translates to:
  /// **'编辑场景卡片'**
  String get edit_scene_card_26a1f3;

  /// No description provided for @edit_node_6b35b5.
  ///
  /// In zh, this message translates to:
  /// **'编辑节点'**
  String get edit_node_6b35b5;

  /// No description provided for @edit_group_57d305.
  ///
  /// In zh, this message translates to:
  /// **'编辑节点组'**
  String get edit_group_57d305;

  /// No description provided for @edit_node_group_809808.
  ///
  /// In zh, this message translates to:
  /// **'编辑节点组'**
  String get edit_node_group_809808;

  /// No description provided for @group_kind_section_5a1c7e.
  ///
  /// In zh, this message translates to:
  /// **'节点组类型'**
  String get group_kind_section_5a1c7e;

  /// No description provided for @group_kind_selector_desc_2b4d6f.
  ///
  /// In zh, this message translates to:
  /// **'按所选节点顺序排列，可手动控制使用哪一个。'**
  String get group_kind_selector_desc_2b4d6f;

  /// No description provided for @group_kind_urltest_desc_7e9a1c.
  ///
  /// In zh, this message translates to:
  /// **'自动测试成员节点延迟并选择最低延迟的节点。'**
  String get group_kind_urltest_desc_7e9a1c;

  /// No description provided for @group_kind_fallback_desc_4c6f8b.
  ///
  /// In zh, this message translates to:
  /// **'优先使用排在前面的节点，不可用时按顺序故障转移。'**
  String get group_kind_fallback_desc_4c6f8b;

  /// No description provided for @group_dynamic_section_3f8d2a.
  ///
  /// In zh, this message translates to:
  /// **'动态成员'**
  String get group_dynamic_section_3f8d2a;

  /// No description provided for @group_dynamic_hint_9c4e1b.
  ///
  /// In zh, this message translates to:
  /// **'关键词或地区会自动纳入匹配节点，并与手动勾选的节点合并。'**
  String get group_dynamic_hint_9c4e1b;

  /// No description provided for @group_pick_nodes_hint_6a2d7c.
  ///
  /// In zh, this message translates to:
  /// **'点按节点切换勾选；搜索只筛选当前列表，不会取消已选节点。'**
  String get group_pick_nodes_hint_6a2d7c;

  /// No description provided for @select_all_1c7e9a.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get select_all_1c7e9a;

  /// No description provided for @edit_rule_8fc6c7.
  ///
  /// In zh, this message translates to:
  /// **'编辑规则'**
  String get edit_rule_8fc6c7;

  /// No description provided for @edit_subscription_f6de46.
  ///
  /// In zh, this message translates to:
  /// **'编辑订阅'**
  String get edit_subscription_f6de46;

  /// No description provided for @missing_a22b4f.
  ///
  /// In zh, this message translates to:
  /// **'缺失'**
  String get missing_a22b4f;

  /// No description provided for @missing_server_acbe43.
  ///
  /// In zh, this message translates to:
  /// **'缺少 server'**
  String get missing_server_acbe43;

  /// No description provided for @network_check_58441d.
  ///
  /// In zh, this message translates to:
  /// **'网络自检'**
  String get network_check_58441d;

  /// No description provided for @network_error_cannot_reach_the_serve_839436.
  ///
  /// In zh, this message translates to:
  /// **'网络错误，无法连接到服务器'**
  String get network_error_cannot_reach_the_serve_839436;

  /// No description provided for @network_error_arg0_2fa645.
  ///
  /// In zh, this message translates to:
  /// **'网络错误：{arg0}'**
  String network_error_arg0_2fa645(String arg0);

  /// No description provided for @auto_214d40.
  ///
  /// In zh, this message translates to:
  /// **'规则'**
  String get auto_214d40;

  /// No description provided for @auto_select_ee3d97.
  ///
  /// In zh, this message translates to:
  /// **'自动优选'**
  String get auto_select_ee3d97;

  /// No description provided for @auto_select_urltest_533009.
  ///
  /// In zh, this message translates to:
  /// **'自动优选 (URLTest)'**
  String get auto_select_urltest_533009;

  /// No description provided for @automation_8d960c.
  ///
  /// In zh, this message translates to:
  /// **'启动与省电'**
  String get automation_8d960c;

  /// No description provided for @power_saver_section_5e2a1c.
  ///
  /// In zh, this message translates to:
  /// **'省电'**
  String get power_saver_section_5e2a1c;

  /// No description provided for @power_saver_title_3a9c1d.
  ///
  /// In zh, this message translates to:
  /// **'一键省电'**
  String get power_saver_title_3a9c1d;

  /// No description provided for @power_saver_subtitle_8f4b2e.
  ///
  /// In zh, this message translates to:
  /// **'开启后暂停后台实时监控与自动刷新、降低轮询频率；Android 已连接时退到后台还会释放界面进程以省内存。不会断开连接或降低代理速度，重进 App 会重新加载界面'**
  String get power_saver_subtitle_8f4b2e;

  /// No description provided for @power_saver_active_6d1e7f.
  ///
  /// In zh, this message translates to:
  /// **'省电中'**
  String get power_saver_active_6d1e7f;

  /// No description provided for @auto_check_for_updates_9f2fd1.
  ///
  /// In zh, this message translates to:
  /// **'自动检查更新'**
  String get auto_check_for_updates_9f2fd1;

  /// No description provided for @auto_mode_c9bc16.
  ///
  /// In zh, this message translates to:
  /// **'自动模式'**
  String get auto_mode_c9bc16;

  /// No description provided for @auto_select_f70f0b.
  ///
  /// In zh, this message translates to:
  /// **'自动选择'**
  String get auto_select_f70f0b;

  /// No description provided for @auto_rule_5507cc.
  ///
  /// In zh, this message translates to:
  /// **'自动（规则）'**
  String get auto_rule_5507cc;

  /// No description provided for @custom_2fc91a.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get custom_2fc91a;

  /// No description provided for @custom_direct_dns_1ae883.
  ///
  /// In zh, this message translates to:
  /// **'自定义直连 DNS'**
  String get custom_direct_dns_1ae883;

  /// No description provided for @custom_groups_c8726a.
  ///
  /// In zh, this message translates to:
  /// **'自定义节点组'**
  String get custom_groups_c8726a;

  /// No description provided for @custom_rule_0ae27e.
  ///
  /// In zh, this message translates to:
  /// **'自定义规则'**
  String get custom_rule_0ae27e;

  /// No description provided for @custom_rules_arg0_arg1_0e3ac8.
  ///
  /// In zh, this message translates to:
  /// **'自定义规则 ({arg0}/{arg1})'**
  String custom_rules_arg0_arg1_0e3ac8(String arg0, String arg1);

  /// No description provided for @custom_remote_dns_463dd0.
  ///
  /// In zh, this message translates to:
  /// **'自定义远程 DNS'**
  String get custom_remote_dns_463dd0;

  /// No description provided for @node_b85017.
  ///
  /// In zh, this message translates to:
  /// **'节点名称'**
  String get node_b85017;

  /// No description provided for @node_name_311d55.
  ///
  /// In zh, this message translates to:
  /// **'节点名称'**
  String get node_name_311d55;

  /// No description provided for @name_2ca1a7.
  ///
  /// In zh, this message translates to:
  /// **'节点名称'**
  String get name_2ca1a7;

  /// No description provided for @group_d22ea7.
  ///
  /// In zh, this message translates to:
  /// **'节点组'**
  String get group_d22ea7;

  /// No description provided for @groups_c1a323.
  ///
  /// In zh, this message translates to:
  /// **'节点组'**
  String get groups_c1a323;

  /// No description provided for @group_arg0_0c7098.
  ///
  /// In zh, this message translates to:
  /// **'节点组 · {arg0}'**
  String group_arg0_0c7098(String arg0);

  /// No description provided for @group_name_e20c6a.
  ///
  /// In zh, this message translates to:
  /// **'节点组名称'**
  String get group_name_e20c6a;

  /// No description provided for @nodes_arg0_matches_85cc1c.
  ///
  /// In zh, this message translates to:
  /// **'节点（匹配 {arg0} 个）'**
  String nodes_arg0_matches_85cc1c(String arg0);

  /// No description provided for @nodes_top_12_by_latency_search_for_a_969d99.
  ///
  /// In zh, this message translates to:
  /// **'节点（延迟最低前 12 个，可搜索全部）'**
  String get nodes_top_12_by_latency_search_for_a_969d99;

  /// No description provided for @range_arg0_arg1_d221b6.
  ///
  /// In zh, this message translates to:
  /// **'范围 {arg0}–{arg1}'**
  String range_arg0_arg1_d221b6(String arg0, String arg1);

  /// No description provided for @form_ae37a4.
  ///
  /// In zh, this message translates to:
  /// **'表单模式'**
  String get form_ae37a4;

  /// No description provided for @rule_sets_srs_4698e1.
  ///
  /// In zh, this message translates to:
  /// **'规则集 (.srs)'**
  String get rule_sets_srs_4698e1;

  /// No description provided for @rule_sets_srs_bba75a.
  ///
  /// In zh, this message translates to:
  /// **'规则集 (.srs) 绑定'**
  String get rule_sets_srs_bba75a;

  /// No description provided for @rule_sets_arg0_arg1_d10bae.
  ///
  /// In zh, this message translates to:
  /// **'规则集 ({arg0}/{arg1})'**
  String rule_sets_arg0_arg1_d10bae(String arg0, String arg1);

  /// No description provided for @rule_sets_updated_arg0_7923fb.
  ///
  /// In zh, this message translates to:
  /// **'规则集更新完成：{arg0} 个'**
  String rule_sets_updated_arg0_7923fb(String arg0);

  /// No description provided for @rule_sets_updated_arg0_ok_arg1_faile_85372b.
  ///
  /// In zh, this message translates to:
  /// **'规则集更新完成：成功 {arg0}，失败 {arg1}'**
  String rule_sets_updated_arg0_ok_arg1_faile_85372b(String arg0, String arg1);

  /// No description provided for @rule_sets_are_already_updating_97c7ed.
  ///
  /// In zh, this message translates to:
  /// **'规则集正在更新中…'**
  String get rule_sets_are_already_updating_97c7ed;

  /// No description provided for @subscriptions_nodes_rules_snapshots_f9baa7.
  ///
  /// In zh, this message translates to:
  /// **'订阅、节点、规则、快照与日志保存在本机。卸载应用或清除数据后即被删除；WebDAV 密码与 Tailscale Auth Key 会从备份中剔除。'**
  String get subscriptions_nodes_rules_snapshots_f9baa7;

  /// No description provided for @download_failed_arg0_e74afd.
  ///
  /// In zh, this message translates to:
  /// **'订阅下载失败：{arg0}'**
  String download_failed_arg0_e74afd(String arg0);

  /// No description provided for @subscription_and_rule_set_downloads_af1394.
  ///
  /// In zh, this message translates to:
  /// **'订阅与规则集下载、应用更新源、WebDAV 同步、局域网互传、出口 IP 检测（ip-api.com）、DNS 测速、代理节点与 Tailscale 控制面。Routa 没有自有后端服务器。'**
  String get subscription_and_rule_set_downloads_af1394;

  /// No description provided for @import_failed_arg0_7ac73f.
  ///
  /// In zh, this message translates to:
  /// **'订阅导入失败：{arg0}'**
  String import_failed_arg0_7ac73f(String arg0);

  /// No description provided for @subscription_auto_update_7eb2f3.
  ///
  /// In zh, this message translates to:
  /// **'订阅自动更新'**
  String get subscription_auto_update_7eb2f3;

  /// No description provided for @subscription_url_c4aac8.
  ///
  /// In zh, this message translates to:
  /// **'订阅链接'**
  String get subscription_url_c4aac8;

  /// No description provided for @url_a78d26.
  ///
  /// In zh, this message translates to:
  /// **'订阅链接'**
  String get url_a78d26;

  /// No description provided for @use_f37df1.
  ///
  /// In zh, this message translates to:
  /// **'设为出口'**
  String get use_f37df1;

  /// No description provided for @set_as_exit_035582.
  ///
  /// In zh, this message translates to:
  /// **'设为当前出口'**
  String get set_as_exit_035582;

  /// No description provided for @settings_175f87.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings_175f87;

  /// No description provided for @diagnostics_core_6fcc6a.
  ///
  /// In zh, this message translates to:
  /// **'诊断与内核'**
  String get diagnostics_core_6fcc6a;

  /// No description provided for @diagnostic_tools_d6a652.
  ///
  /// In zh, this message translates to:
  /// **'诊断工具'**
  String get diagnostic_tools_d6a652;

  /// No description provided for @domain_already_exists_in_arg0_6f70eb.
  ///
  /// In zh, this message translates to:
  /// **'该域名已在场景「{arg0}」中'**
  String domain_already_exists_in_arg0_6f70eb(String arg0);

  /// No description provided for @this_feed_provides_no_download_link_8c50ad.
  ///
  /// In zh, this message translates to:
  /// **'该更新源未提供下载地址'**
  String get this_feed_provides_no_download_link_8c50ad;

  /// No description provided for @no_rules_match_this_filter_f3d6a9.
  ///
  /// In zh, this message translates to:
  /// **'该筛选下暂无规则'**
  String get no_rules_match_this_filter_f3d6a9;

  /// No description provided for @this_connection_has_no_domain_or_ip_24f598.
  ///
  /// In zh, this message translates to:
  /// **'该连接没有可用的域名或 IP'**
  String get this_connection_has_no_domain_or_ip_24f598;

  /// No description provided for @language_b91d33.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get language_b91d33;

  /// No description provided for @import_and_enable_a_subscription_fir_06937e.
  ///
  /// In zh, this message translates to:
  /// **'请先导入并启用订阅'**
  String get import_and_enable_a_subscription_fir_06937e;

  /// No description provided for @connect_first_to_test_latency_e6ba09.
  ///
  /// In zh, this message translates to:
  /// **'请先连接后再测速'**
  String get connect_first_to_test_latency_e6ba09;

  /// No description provided for @configure_a_webdav_url_first_f4a1ae.
  ///
  /// In zh, this message translates to:
  /// **'请先配置 WebDAV 地址'**
  String get configure_a_webdav_url_first_f4a1ae;

  /// No description provided for @allow_routa_to_install_unknown_apps_093a6a.
  ///
  /// In zh, this message translates to:
  /// **'请在系统设置中允许 Routa 安装未知应用，然后返回点击「重新安装」。'**
  String get allow_routa_to_install_unknown_apps_093a6a;

  /// No description provided for @value_is_required_dbf8c3.
  ///
  /// In zh, this message translates to:
  /// **'请填写匹配内容'**
  String get value_is_required_dbf8c3;

  /// No description provided for @please_enter_a_scene_name_7468b4.
  ///
  /// In zh, this message translates to:
  /// **'请填写场景名称'**
  String get please_enter_a_scene_name_7468b4;

  /// No description provided for @enter_a_valid_server_and_port_45b1d2.
  ///
  /// In zh, this message translates to:
  /// **'请填写有效的服务器与端口'**
  String get enter_a_valid_server_and_port_45b1d2;

  /// No description provided for @header_line_arg0_must_be_key_value_573757.
  ///
  /// In zh, this message translates to:
  /// **'请求头第 {arg0} 行格式应为 Key: Value'**
  String header_line_arg0_must_be_key_value_573757(String arg0);

  /// No description provided for @headers_key_value_per_line_c1ee20.
  ///
  /// In zh, this message translates to:
  /// **'请求头（每行 Key: Value）'**
  String get headers_key_value_per_line_c1ee20;

  /// No description provided for @enter_a_dns_address_28a100.
  ///
  /// In zh, this message translates to:
  /// **'请输入 DNS 地址'**
  String get enter_a_dns_address_28a100;

  /// No description provided for @enter_the_share_link_d78bf0.
  ///
  /// In zh, this message translates to:
  /// **'请输入分享链接'**
  String get enter_the_share_link_d78bf0;

  /// No description provided for @enter_a_valid_ip_cidr_e_g_10_0_0_0_8_d42d2f.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效 IP/CIDR，如 10.0.0.0/8 或 1.1.1.1/32'**
  String get enter_a_valid_ip_cidr_e_g_10_0_0_0_8_d42d2f;

  /// No description provided for @enter_a_valid_domain_suffix_e_g_open_9e9152.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效域名后缀，如 openai.com'**
  String get enter_a_valid_domain_suffix_e_g_open_9e9152;

  /// No description provided for @enter_a_valid_domain_or_ip_2ad9db.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效域名或 IP'**
  String get enter_a_valid_domain_or_ip_2ad9db;

  /// No description provided for @enter_a_valid_domain_e_g_api_example_d6dadf.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效域名，如 api.example.com'**
  String get enter_a_valid_domain_e_g_api_example_d6dadf;

  /// No description provided for @enter_a_valid_package_name_e_g_com_e_bce0e7.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效应用包名，如 com.example.app'**
  String get enter_a_valid_package_name_e_g_com_e_bce0e7;

  /// No description provided for @enter_a_valid_http_s_srs_url_b1a57e.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) .srs 链接'**
  String get enter_a_valid_http_s_srs_url_b1a57e;

  /// No description provided for @enter_a_valid_http_s_url_38cf78.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) 地址'**
  String get enter_a_valid_http_s_url_38cf78;

  /// No description provided for @enter_a_valid_http_s_rule_set_url_19d391.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) 规则集链接'**
  String get enter_a_valid_http_s_rule_set_url_19d391;

  /// No description provided for @enter_a_valid_http_s_subscription_ur_c091d6.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) 订阅链接'**
  String get enter_a_valid_http_s_subscription_ur_c091d6;

  /// No description provided for @to_333f36.
  ///
  /// In zh, this message translates to:
  /// **'超时'**
  String get to_333f36;

  /// No description provided for @timeout_6b9cb8.
  ///
  /// In zh, this message translates to:
  /// **'超时'**
  String get timeout_6b9cb8;

  /// No description provided for @system_aa847a.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get system_aa847a;

  /// No description provided for @match_your_wallpaper_and_system_colo_d31c18.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统壁纸与主题色'**
  String get match_your_wallpaper_and_system_colo_d31c18;

  /// No description provided for @follow_the_currently_selected_node_a_c26615.
  ///
  /// In zh, this message translates to:
  /// **'跟随首页当前选择的节点或自动优选'**
  String get follow_the_currently_selected_node_a_c26615;

  /// No description provided for @insecure_021c57.
  ///
  /// In zh, this message translates to:
  /// **'跳过校验'**
  String get insecure_021c57;

  /// No description provided for @tap_the_button_to_connect_79cc05.
  ///
  /// In zh, this message translates to:
  /// **'轻触按钮开启连接'**
  String get tap_the_button_to_connect_79cc05;

  /// No description provided for @inspect_domain_or_ip_0c18c2.
  ///
  /// In zh, this message translates to:
  /// **'输入域名或 IP 检测分流'**
  String get inspect_domain_or_ip_0c18c2;

  /// No description provided for @enter_a_custom_dns_server_96236a.
  ///
  /// In zh, this message translates to:
  /// **'输入自定义 DNS 服务器'**
  String get enter_a_custom_dns_server_96236a;

  /// No description provided for @no_inline_domains_yet_add_a_domain_o_5f1278.
  ///
  /// In zh, this message translates to:
  /// **'还没有内置域名，可添加域名或 IP。'**
  String get no_inline_domains_yet_add_a_domain_o_5f1278;

  /// No description provided for @process_e14613.
  ///
  /// In zh, this message translates to:
  /// **'进程'**
  String get process_e14613;

  /// No description provided for @process_name_f51db5.
  ///
  /// In zh, this message translates to:
  /// **'进程名'**
  String get process_name_f51db5;

  /// No description provided for @process_name_cannot_contain_spaces_d44ea4.
  ///
  /// In zh, this message translates to:
  /// **'进程名不能包含空格'**
  String get process_name_cannot_contain_spaces_d44ea4;

  /// No description provided for @remote_dns_be9286.
  ///
  /// In zh, this message translates to:
  /// **'远程 DNS'**
  String get remote_dns_be9286;

  /// No description provided for @remote_dns_arg0_arg1_ms_168532.
  ///
  /// In zh, this message translates to:
  /// **'远程 DNS：{arg0} {arg1} ms'**
  String remote_dns_arg0_arg1_ms_168532(String arg0, String arg1);

  /// No description provided for @full_url_of_the_remote_backup_file_fe82d1.
  ///
  /// In zh, this message translates to:
  /// **'远端备份文件的完整地址'**
  String get full_url_of_the_remote_backup_file_fe82d1;

  /// No description provided for @remote_file_url_876581.
  ///
  /// In zh, this message translates to:
  /// **'远端文件地址'**
  String get remote_file_url_876581;

  /// No description provided for @remote_folder_is_missing_create_it_o_97e118.
  ///
  /// In zh, this message translates to:
  /// **'远端目录不存在，请先在 WebDAV 服务器上创建目录'**
  String get remote_folder_is_missing_create_it_o_97e118;

  /// No description provided for @connect_5752f8.
  ///
  /// In zh, this message translates to:
  /// **'连接'**
  String get connect_5752f8;

  /// No description provided for @connection_network_a55131.
  ///
  /// In zh, this message translates to:
  /// **'连接与网络'**
  String get connection_network_a55131;

  /// No description provided for @connecting_56d14c.
  ///
  /// In zh, this message translates to:
  /// **'连接中…'**
  String get connecting_56d14c;

  /// No description provided for @connect_to_test_latency_ddd8d4.
  ///
  /// In zh, this message translates to:
  /// **'连接后可测速'**
  String get connect_to_test_latency_ddd8d4;

  /// No description provided for @connect_first_to_switch_this_group_7ef4fb.
  ///
  /// In zh, this message translates to:
  /// **'连接后才能切换该分组'**
  String get connect_first_to_switch_this_group_7ef4fb;

  /// No description provided for @connect_first_to_test_latency_2a9c04.
  ///
  /// In zh, this message translates to:
  /// **'连接后才能测速'**
  String get connect_first_to_test_latency_2a9c04;

  /// No description provided for @connection_error_82d608.
  ///
  /// In zh, this message translates to:
  /// **'连接失败'**
  String get connection_error_82d608;

  /// No description provided for @reach_tailnet_devices_accept_routes_d6abb6.
  ///
  /// In zh, this message translates to:
  /// **'连接尾网设备 / 接受子网路由 / 使用 Exit Node'**
  String get reach_tailnet_devices_accept_routes_d6abb6;

  /// No description provided for @error_f24e19.
  ///
  /// In zh, this message translates to:
  /// **'连接异常'**
  String get error_f24e19;

  /// No description provided for @while_connected_exit_the_ui_process_89f7ce.
  ///
  /// In zh, this message translates to:
  /// **'连接时切到后台约 2 秒后退出界面进程，仅保留 VPN 内核；重新打开需冷启动'**
  String get while_connected_exit_the_ui_process_89f7ce;

  /// No description provided for @connection_timed_out_d39519.
  ///
  /// In zh, this message translates to:
  /// **'连接超时，请检查网络或服务器地址'**
  String get connection_timed_out_d39519;

  /// No description provided for @quit_routa_ea36e2.
  ///
  /// In zh, this message translates to:
  /// **'退出 Routa'**
  String get quit_routa_ea36e2;

  /// No description provided for @choose_one_for_latency_tests_b35245.
  ///
  /// In zh, this message translates to:
  /// **'选择一个用于节点延迟测试'**
  String get choose_one_for_latency_tests_b35245;

  /// No description provided for @choose_a_mode_above_to_pick_apps_you_1fece2.
  ///
  /// In zh, this message translates to:
  /// **'选择一种分流模式后，可在下方挑选应用；已选列表会一直保留。'**
  String get choose_a_mode_above_to_pick_apps_you_1fece2;

  /// No description provided for @destination_cabf82.
  ///
  /// In zh, this message translates to:
  /// **'选择出口'**
  String get destination_cabf82;

  /// No description provided for @select_backup_7c4f23.
  ///
  /// In zh, this message translates to:
  /// **'选择备份文件'**
  String get select_backup_7c4f23;

  /// No description provided for @choose_node_group_043119.
  ///
  /// In zh, this message translates to:
  /// **'选择指定节点 / 节点组…'**
  String get choose_node_group_043119;

  /// No description provided for @select_file_6c9680.
  ///
  /// In zh, this message translates to:
  /// **'选择文件'**
  String get select_file_6c9680;

  /// No description provided for @notifications_shortcuts_579b76.
  ///
  /// In zh, this message translates to:
  /// **'通知与快捷方式'**
  String get notifications_shortcuts_579b76;

  /// No description provided for @live_speed_in_notification_4f4bb3.
  ///
  /// In zh, this message translates to:
  /// **'通知栏实时速率'**
  String get live_speed_in_notification_4f4bb3;

  /// No description provided for @show_node_name_in_notification_ae13dd.
  ///
  /// In zh, this message translates to:
  /// **'通知栏显示节点名称'**
  String get show_node_name_in_notification_ae13dd;

  /// No description provided for @your_data_stays_on_your_device_843ee3.
  ///
  /// In zh, this message translates to:
  /// **'配置与数据仅保存在本机'**
  String get your_data_stays_on_your_device_843ee3;

  /// No description provided for @config_validation_eaa176.
  ///
  /// In zh, this message translates to:
  /// **'配置校验'**
  String get config_validation_eaa176;

  /// No description provided for @config_preview_1fc4dc.
  ///
  /// In zh, this message translates to:
  /// **'配置预览'**
  String get config_preview_1fc4dc;

  /// No description provided for @reinstall_262dda.
  ///
  /// In zh, this message translates to:
  /// **'重新安装'**
  String get reinstall_262dda;

  /// No description provided for @run_again_9a8478.
  ///
  /// In zh, this message translates to:
  /// **'重新检测'**
  String get run_again_9a8478;

  /// No description provided for @re_detect_core_db1c31.
  ///
  /// In zh, this message translates to:
  /// **'重新检测内核'**
  String get re_detect_core_db1c31;

  /// No description provided for @retry_303964.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry_303964;

  /// No description provided for @retry_download_1a69da.
  ///
  /// In zh, this message translates to:
  /// **'重试下载'**
  String get retry_download_1a69da;

  /// No description provided for @invalid_link_279ee2.
  ///
  /// In zh, this message translates to:
  /// **'链接格式无效'**
  String get invalid_link_279ee2;

  /// No description provided for @no_expiry_b8cc0a.
  ///
  /// In zh, this message translates to:
  /// **'长期有效'**
  String get no_expiry_b8cc0a;

  /// No description provided for @flashlight_639cac.
  ///
  /// In zh, this message translates to:
  /// **'闪光灯'**
  String get flashlight_639cac;

  /// No description provided for @extra_optional_ecd6bf.
  ///
  /// In zh, this message translates to:
  /// **'附加参数（可选）'**
  String get extra_optional_ecd6bf;

  /// No description provided for @privacy_8b8a68.
  ///
  /// In zh, this message translates to:
  /// **'隐私说明'**
  String get privacy_8b8a68;

  /// No description provided for @privacy_policy_09b498.
  ///
  /// In zh, this message translates to:
  /// **'隐私说明'**
  String get privacy_policy_09b498;

  /// No description provided for @hide_ip_c3aeae.
  ///
  /// In zh, this message translates to:
  /// **'隐藏完整 IP'**
  String get hide_ip_c3aeae;

  /// No description provided for @administrator_required_a9aea5.
  ///
  /// In zh, this message translates to:
  /// **'需要管理员权限'**
  String get administrator_required_a9aea5;

  /// No description provided for @requires_admin_prompts_to_restart_62d618.
  ///
  /// In zh, this message translates to:
  /// **'需要管理员权限，开启后将提示重启'**
  String get requires_admin_prompts_to_restart_62d618;

  /// No description provided for @preview_the_generated_sing_box_json_a0fb8e.
  ///
  /// In zh, this message translates to:
  /// **'预览当前生成的 sing-box JSON'**
  String get preview_the_generated_sing_box_json_a0fb8e;

  /// No description provided for @show_activity_logs_on_home_a8103a.
  ///
  /// In zh, this message translates to:
  /// **'首页显示活动与日志入口'**
  String get show_activity_logs_on_home_a8103a;

  /// No description provided for @advanced_5fce65.
  ///
  /// In zh, this message translates to:
  /// **'高级'**
  String get advanced_5fce65;

  /// No description provided for @advanced_connection_1bc5cc.
  ///
  /// In zh, this message translates to:
  /// **'高级连接'**
  String get advanced_connection_1bc5cc;

  /// No description provided for @default_proxy_936134.
  ///
  /// In zh, this message translates to:
  /// **'默认代理'**
  String get default_proxy_936134;

  /// No description provided for @official_control_plane_default_adf6ed.
  ///
  /// In zh, this message translates to:
  /// **'默认官方控制面'**
  String get official_control_plane_default_adf6ed;

  /// No description provided for @default_894fc0.
  ///
  /// In zh, this message translates to:
  /// **'默认排序'**
  String get default_894fc0;

  /// No description provided for @system_hostname_962464.
  ///
  /// In zh, this message translates to:
  /// **'默认设备名'**
  String get system_hostname_962464;

  /// No description provided for @default_order_6bb479.
  ///
  /// In zh, this message translates to:
  /// **'默认顺序'**
  String get default_order_6bb479;

  /// No description provided for @arg0_skipped_3e89df.
  ///
  /// In zh, this message translates to:
  /// **'（跳过 {arg0} 项）'**
  String arg0_skipped_3e89df(String arg0);

  /// No description provided for @region_hk.
  ///
  /// In zh, this message translates to:
  /// **'香港'**
  String get region_hk;

  /// No description provided for @region_jp.
  ///
  /// In zh, this message translates to:
  /// **'日本'**
  String get region_jp;

  /// No description provided for @region_us.
  ///
  /// In zh, this message translates to:
  /// **'美国'**
  String get region_us;

  /// No description provided for @region_sg.
  ///
  /// In zh, this message translates to:
  /// **'新加坡'**
  String get region_sg;

  /// No description provided for @region_tw.
  ///
  /// In zh, this message translates to:
  /// **'台湾'**
  String get region_tw;

  /// No description provided for @region_kr.
  ///
  /// In zh, this message translates to:
  /// **'韩国'**
  String get region_kr;

  /// No description provided for @region_gb.
  ///
  /// In zh, this message translates to:
  /// **'英国'**
  String get region_gb;

  /// No description provided for @region_de.
  ///
  /// In zh, this message translates to:
  /// **'德国'**
  String get region_de;

  /// No description provided for @region_fr.
  ///
  /// In zh, this message translates to:
  /// **'法国'**
  String get region_fr;

  /// No description provided for @region_ca.
  ///
  /// In zh, this message translates to:
  /// **'加拿大'**
  String get region_ca;

  /// No description provided for @region_au.
  ///
  /// In zh, this message translates to:
  /// **'澳大利亚'**
  String get region_au;

  /// No description provided for @region_nl.
  ///
  /// In zh, this message translates to:
  /// **'荷兰'**
  String get region_nl;

  /// No description provided for @region_ru.
  ///
  /// In zh, this message translates to:
  /// **'俄罗斯'**
  String get region_ru;

  /// No description provided for @region_tr.
  ///
  /// In zh, this message translates to:
  /// **'土耳其'**
  String get region_tr;

  /// No description provided for @region_in.
  ///
  /// In zh, this message translates to:
  /// **'印度'**
  String get region_in;

  /// No description provided for @region_other.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get region_other;

  /// No description provided for @dns_cloudflare_label.
  ///
  /// In zh, this message translates to:
  /// **'Cloudflare (1.1.1.1)'**
  String get dns_cloudflare_label;

  /// No description provided for @dns_google_label.
  ///
  /// In zh, this message translates to:
  /// **'Google (8.8.8.8)'**
  String get dns_google_label;

  /// No description provided for @dns_quad9_label.
  ///
  /// In zh, this message translates to:
  /// **'Quad9 (9.9.9.9)'**
  String get dns_quad9_label;

  /// No description provided for @dns_custom_label.
  ///
  /// In zh, this message translates to:
  /// **'自定义 DNS…'**
  String get dns_custom_label;

  /// No description provided for @dns_ali_label.
  ///
  /// In zh, this message translates to:
  /// **'阿里 DNS (223.5.5.5)'**
  String get dns_ali_label;

  /// No description provided for @dns_dnspod_label.
  ///
  /// In zh, this message translates to:
  /// **'DNSPod (119.29.29.29)'**
  String get dns_dnspod_label;

  /// No description provided for @dns_system_label.
  ///
  /// In zh, this message translates to:
  /// **'系统本地 DNS'**
  String get dns_system_label;

  /// No description provided for @accent_obsidian.
  ///
  /// In zh, this message translates to:
  /// **'曜石'**
  String get accent_obsidian;

  /// No description provided for @accent_emerald.
  ///
  /// In zh, this message translates to:
  /// **'翡翠'**
  String get accent_emerald;

  /// No description provided for @accent_cobalt.
  ///
  /// In zh, this message translates to:
  /// **'Google 蓝'**
  String get accent_cobalt;

  /// No description provided for @accent_amber.
  ///
  /// In zh, this message translates to:
  /// **'琥珀'**
  String get accent_amber;

  /// No description provided for @scene_ai_title.
  ///
  /// In zh, this message translates to:
  /// **'AI 服务'**
  String get scene_ai_title;

  /// No description provided for @scene_ai_desc.
  ///
  /// In zh, this message translates to:
  /// **'OpenAI · Claude · Gemini · Cursor'**
  String get scene_ai_desc;

  /// No description provided for @scene_dev_title.
  ///
  /// In zh, this message translates to:
  /// **'开发与技术服务'**
  String get scene_dev_title;

  /// No description provided for @scene_dev_desc.
  ///
  /// In zh, this message translates to:
  /// **'GitHub · Docker · npm · PyPI'**
  String get scene_dev_desc;

  /// No description provided for @scene_streaming_title.
  ///
  /// In zh, this message translates to:
  /// **'流媒体'**
  String get scene_streaming_title;

  /// No description provided for @scene_streaming_desc.
  ///
  /// In zh, this message translates to:
  /// **'YouTube · Netflix · Disney+ · Spotify'**
  String get scene_streaming_desc;

  /// No description provided for @scene_cn_lan_title.
  ///
  /// In zh, this message translates to:
  /// **'国内与局域网'**
  String get scene_cn_lan_title;

  /// No description provided for @scene_cn_lan_desc.
  ///
  /// In zh, this message translates to:
  /// **'大陆站点、私有网段与本地地址直连'**
  String get scene_cn_lan_desc;

  /// No description provided for @scene_ads_title.
  ///
  /// In zh, this message translates to:
  /// **'广告与追踪拦截'**
  String get scene_ads_title;

  /// No description provided for @scene_ads_desc.
  ///
  /// In zh, this message translates to:
  /// **'拦截常见广告、统计与追踪域名'**
  String get scene_ads_desc;

  /// No description provided for @ruleset_ai_global.
  ///
  /// In zh, this message translates to:
  /// **'AI 服务（海外）'**
  String get ruleset_ai_global;

  /// No description provided for @ruleset_dev.
  ///
  /// In zh, this message translates to:
  /// **'开发者服务'**
  String get ruleset_dev;

  /// No description provided for @ruleset_cn_domain.
  ///
  /// In zh, this message translates to:
  /// **'中国大陆域名'**
  String get ruleset_cn_domain;

  /// No description provided for @ruleset_cn_ip.
  ///
  /// In zh, this message translates to:
  /// **'中国大陆 IP'**
  String get ruleset_cn_ip;

  /// No description provided for @ruleset_ads.
  ///
  /// In zh, this message translates to:
  /// **'广告与追踪'**
  String get ruleset_ads;

  /// No description provided for @match_domain_suffix.
  ///
  /// In zh, this message translates to:
  /// **'域名后缀'**
  String get match_domain_suffix;

  /// No description provided for @match_domain.
  ///
  /// In zh, this message translates to:
  /// **'完整域名'**
  String get match_domain;

  /// No description provided for @match_domain_keyword.
  ///
  /// In zh, this message translates to:
  /// **'域名关键词'**
  String get match_domain_keyword;

  /// No description provided for @match_domain_regex.
  ///
  /// In zh, this message translates to:
  /// **'域名正则'**
  String get match_domain_regex;

  /// No description provided for @match_ip_cidr.
  ///
  /// In zh, this message translates to:
  /// **'IP / CIDR'**
  String get match_ip_cidr;

  /// No description provided for @match_port.
  ///
  /// In zh, this message translates to:
  /// **'目标端口'**
  String get match_port;

  /// No description provided for @match_process_name.
  ///
  /// In zh, this message translates to:
  /// **'进程名'**
  String get match_process_name;

  /// No description provided for @match_package_name.
  ///
  /// In zh, this message translates to:
  /// **'应用包名'**
  String get match_package_name;

  /// No description provided for @built_in_apps_title.
  ///
  /// In zh, this message translates to:
  /// **'常用应用与 Google 服务'**
  String get built_in_apps_title;

  /// No description provided for @network_core_status.
  ///
  /// In zh, this message translates to:
  /// **'内核状态'**
  String get network_core_status;

  /// No description provided for @network_dns_lookup.
  ///
  /// In zh, this message translates to:
  /// **'DNS 解析'**
  String get network_dns_lookup;

  /// No description provided for @network_connectivity.
  ///
  /// In zh, this message translates to:
  /// **'网络连通性'**
  String get network_connectivity;

  /// No description provided for @network_exit_ip.
  ///
  /// In zh, this message translates to:
  /// **'出口 IP'**
  String get network_exit_ip;

  /// No description provided for @network_active_latency.
  ///
  /// In zh, this message translates to:
  /// **'当前节点延迟'**
  String get network_active_latency;

  /// No description provided for @nav_connect.
  ///
  /// In zh, this message translates to:
  /// **'连接'**
  String get nav_connect;

  /// No description provided for @nav_proxies.
  ///
  /// In zh, this message translates to:
  /// **'线路'**
  String get nav_proxies;

  /// No description provided for @nav_settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get nav_settings;

  /// No description provided for @group_kind_auto.
  ///
  /// In zh, this message translates to:
  /// **'自动优选'**
  String get group_kind_auto;

  /// No description provided for @group_kind_failover.
  ///
  /// In zh, this message translates to:
  /// **'故障转移'**
  String get group_kind_failover;

  /// No description provided for @group_kind_manual.
  ///
  /// In zh, this message translates to:
  /// **'手动选择'**
  String get group_kind_manual;

  /// No description provided for @group_summary_nodes_arg0_arg1_arg2.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} · {arg1} 节点{arg2}'**
  String group_summary_nodes_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  );

  /// No description provided for @group_target_subtitle_arg0_arg1.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} · {arg1} 个节点'**
  String group_target_subtitle_arg0_arg1(String arg0, String arg1);

  /// No description provided for @group_nodes_count_kind_arg0_arg1.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 节点 · {arg1}'**
  String group_nodes_count_kind_arg0_arg1(String arg0, String arg1);

  /// No description provided for @group_current_suffix_arg0.
  ///
  /// In zh, this message translates to:
  /// **' · 当前 {arg0}'**
  String group_current_suffix_arg0(String arg0);

  /// No description provided for @update_failed_suffix.
  ///
  /// In zh, this message translates to:
  /// **' · 上次失败'**
  String get update_failed_suffix;

  /// No description provided for @subscription_status_line_arg0_arg1_arg2_arg3.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 节点{arg1} · 更新 {arg2}{arg3}'**
  String subscription_status_line_arg0_arg1_arg2_arg3(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  );

  /// No description provided for @restore_webdav_confirm_arg0.
  ///
  /// In zh, this message translates to:
  /// **'{arg0}\n将覆盖当前配置（恢复前会自动创建本地快照，且不含敏感凭据）。'**
  String restore_webdav_confirm_arg0(String arg0);

  /// No description provided for @restore_lan_confirm_arg0.
  ///
  /// In zh, this message translates to:
  /// **'{arg0}\n将覆盖当前配置（恢复前会自动创建本地快照）。'**
  String restore_lan_confirm_arg0(String arg0);

  /// No description provided for @subscription_parse_failed_arg0.
  ///
  /// In zh, this message translates to:
  /// **'订阅解析失败{arg0}'**
  String subscription_parse_failed_arg0(String arg0);

  /// No description provided for @no_supported_nodes_arg0.
  ///
  /// In zh, this message translates to:
  /// **'未识别到可用节点{arg0}'**
  String no_supported_nodes_arg0(String arg0);

  /// No description provided for @native_state_connecting.
  ///
  /// In zh, this message translates to:
  /// **'正在连接'**
  String get native_state_connecting;

  /// No description provided for @native_state_connected.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get native_state_connected;

  /// No description provided for @native_state_disconnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在断开'**
  String get native_state_disconnecting;

  /// No description provided for @native_mode_global.
  ///
  /// In zh, this message translates to:
  /// **'全局模式'**
  String get native_mode_global;

  /// No description provided for @native_mode_direct.
  ///
  /// In zh, this message translates to:
  /// **'直连模式'**
  String get native_mode_direct;

  /// No description provided for @native_mode_auto.
  ///
  /// In zh, this message translates to:
  /// **'自动模式'**
  String get native_mode_auto;

  /// No description provided for @native_action_disconnect.
  ///
  /// In zh, this message translates to:
  /// **'断开连接'**
  String get native_action_disconnect;

  /// No description provided for @native_action_cycle_mode.
  ///
  /// In zh, this message translates to:
  /// **'切换模式'**
  String get native_action_cycle_mode;

  /// No description provided for @native_channel_name.
  ///
  /// In zh, this message translates to:
  /// **'Routa VPN 状态'**
  String get native_channel_name;

  /// No description provided for @native_channel_description.
  ///
  /// In zh, this message translates to:
  /// **'VPN 连接状态与实时速率'**
  String get native_channel_description;

  /// No description provided for @native_tile_connecting.
  ///
  /// In zh, this message translates to:
  /// **'正在连接…'**
  String get native_tile_connecting;

  /// No description provided for @native_tile_disconnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在断开…'**
  String get native_tile_disconnecting;

  /// No description provided for @native_tile_off.
  ///
  /// In zh, this message translates to:
  /// **'已关闭'**
  String get native_tile_off;

  /// No description provided for @native_config_check_timeout.
  ///
  /// In zh, this message translates to:
  /// **'配置校验超时'**
  String get native_config_check_timeout;

  /// No description provided for @native_activity_destroyed.
  ///
  /// In zh, this message translates to:
  /// **'页面已关闭'**
  String get native_activity_destroyed;

  /// No description provided for @backup_exported_time_arg0.
  ///
  /// In zh, this message translates to:
  /// **'导出时间：{arg0}'**
  String backup_exported_time_arg0(String arg0);

  /// No description provided for @backup_summary_counts_arg0_arg1_arg2.
  ///
  /// In zh, this message translates to:
  /// **'{arg0} 个订阅 · {arg1} 个节点 · {arg2} 条自定义规则'**
  String backup_summary_counts_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  );

  /// No description provided for @same_signature_update_hint.
  ///
  /// In zh, this message translates to:
  /// **'Android 覆盖更新需使用与当前安装包相同的签名'**
  String get same_signature_update_hint;

  /// No description provided for @notifications_disabled_title.
  ///
  /// In zh, this message translates to:
  /// **'通知权限已关闭'**
  String get notifications_disabled_title;

  /// No description provided for @notifications_disabled_subtitle.
  ///
  /// In zh, this message translates to:
  /// **'点此前往系统设置开启，以显示实时速率与快捷操作'**
  String get notifications_disabled_subtitle;

  /// No description provided for @system_notification_settings.
  ///
  /// In zh, this message translates to:
  /// **'系统通知设置'**
  String get system_notification_settings;

  /// No description provided for @power_saver_subtitle_desktop.
  ///
  /// In zh, this message translates to:
  /// **'非连接/活动页和后台时停止实时遥测与日志流，降低轮询频率'**
  String get power_saver_subtitle_desktop;

  /// No description provided for @confirm_close_all_connections.
  ///
  /// In zh, this message translates to:
  /// **'确认关闭当前所有活跃连接？'**
  String get confirm_close_all_connections;

  /// No description provided for @confirm_clear_history.
  ///
  /// In zh, this message translates to:
  /// **'确认清空所有连接历史记录？'**
  String get confirm_clear_history;

  /// No description provided for @confirm_clear_logs.
  ///
  /// In zh, this message translates to:
  /// **'确认清空所有日志？'**
  String get confirm_clear_logs;

  /// No description provided for @confirm_delete_custom_rule.
  ///
  /// In zh, this message translates to:
  /// **'确认删除这条自定义规则？'**
  String get confirm_delete_custom_rule;

  /// No description provided for @core_redetected.
  ///
  /// In zh, this message translates to:
  /// **'已重新检测内核'**
  String get core_redetected;

  /// No description provided for @export_diagnostic_logs_title.
  ///
  /// In zh, this message translates to:
  /// **'导出诊断日志'**
  String get export_diagnostic_logs_title;

  /// No description provided for @native_vpn_service_crashed.
  ///
  /// In zh, this message translates to:
  /// **'VPN 服务异常崩溃后已停止'**
  String get native_vpn_service_crashed;

  /// No description provided for @native_vpn_repeated_restart.
  ///
  /// In zh, this message translates to:
  /// **'VPN 服务连续异常重启，已停止'**
  String get native_vpn_repeated_restart;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
