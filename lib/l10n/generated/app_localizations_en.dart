// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String imported_arg0_groups_arg1_rules_22fdf7(String arg0, String arg1) {
    return ' · imported $arg0 groups / $arg1 rules';
  }

  @override
  String get auth_key_tskey_empty_to_clear_a8b84f =>
      'Auth Key (tskey-…, empty to clear)';

  @override
  String get dns_url_https_tls_udp_ip_1fb4df =>
      'DNS URL (https:// / tls:// / udp:// / IP)';

  @override
  String get dns_test_failed_no_preset_is_reachab_79e1bb =>
      'DNS test failed: no preset is reachable';

  @override
  String get dns_leak_protection_2a98fe => 'DNS leak protection';

  @override
  String get exit_node_name_or_ip_empty_to_disabl_51b829 =>
      'Exit node name or IP (empty to disable)';

  @override
  String get gplv3_hiddify_sing_box_no_telemetry_a48c53 =>
      'GPLv3 · hiddify-sing-box · No telemetry';

  @override
  String get github_releases_api_or_manifest_json_679778 =>
      'GitHub Releases API or manifest JSON (empty to disable)';

  @override
  String get http_204_urls_need_fewer_handshakes_c0a9cd =>
      'HTTP 204 URLs need fewer handshakes and test faster; HTTPS is stricter but adds handshake latency. The default prefers HTTP.';

  @override
  String invalid_json_arg0_2d098b(String arg0) {
    return 'Invalid JSON: $arg0';
  }

  @override
  String get mtu_range_1280_9000_badbb1 => 'MTU range: 1280–9000';

  @override
  String get mtu_1280_9000_b842a0 => 'MTU (1280–9000)';

  @override
  String get outbound_json_cc9eaa => 'Outbound JSON';

  @override
  String get routa_collects_no_usage_analytics_de_abe32f =>
      'Routa collects no usage analytics, device identifiers or behavioral data, and contains no third-party analytics or ad SDKs.';

  @override
  String get tls_certificate_verification_failed_343fa2 =>
      'TLS certificate verification failed. Check node SNI or system clock.';

  @override
  String get tun_mode_04852f => 'TUN mode';

  @override
  String get tailscale_is_compiled_into_the_core_0967c0 =>
      'Tailscale is compiled into the core outbound; reconnect to apply changes.';

  @override
  String get ui_process_vpn_process_pss_559fbf =>
      'UI process + :vpn process PSS';

  @override
  String get ui_process_routa_core_exe_working_se_e34a5b =>
      'UI process + routa-core.exe working set';

  @override
  String get vpn_for_tunneling_notifications_for_76b677 =>
      'VPN for tunneling; notifications for connection state and speed; camera only for QR scanning; installed-app list for per-app proxy and app routing (icons are loaded on demand and never uploaded); install permission for in-app updates.';

  @override
  String get webdav_sync_752f9c => 'WebDAV sync';

  @override
  String get webdav_url_b89dce => 'WebDAV URL';

  @override
  String get webdav_password_314dcb => 'WebDAV password';

  @override
  String get webdav_username_bbd6b8 => 'WebDAV username';

  @override
  String get webdav_authentication_failed_fa31de =>
      'WebDAV authentication failed';

  @override
  String get webdav_connection_ok_71126c => 'WebDAV connection OK';

  @override
  String get tun_mode_on_windows_creates_a_virtua_a8d6f9 =>
      'TUN mode on Windows creates a virtual adapter and requires restarting Routa as administrator. Restart now?';

  @override
  String get tun_mode_on_windows_requires_adminis_43be45 =>
      'TUN mode on Windows requires administrator privileges. Restart as administrator from Settings → Advanced connection.';

  @override
  String get invalid_server_port_5d2a73 => 'invalid server_port';

  @override
  String get sing_box_outbounds_3c531d => 'sing-box outbounds';

  @override
  String get en_7b333c => 'en';

  @override
  String arg0_nodes_217302(String arg0) {
    return '$arg0 nodes';
  }

  @override
  String arg0_subscriptions_arg1_nodes_c366d4(String arg0, String arg1) {
    return '$arg0 subscriptions · $arg1 nodes';
  }

  @override
  String arg0_scenes_a7f759(String arg0) {
    return '$arg0 scenes';
  }

  @override
  String arg0_d_left_ddc2ec(String arg0) {
    return '${arg0}d left';
  }

  @override
  String arg0_custom_rules_cafa9a(String arg0) {
    return '$arg0 custom rules';
  }

  @override
  String the_snapshot_from_arg0_will_replace_9088b7(String arg0) {
    return 'The snapshot from $arg0 will replace the current configuration (current state is snapshotted first).';
  }

  @override
  String arg0_nodes_bf5930(String arg0) {
    return '$arg0 nodes';
  }

  @override
  String arg0_nodes_lowest_latency_cf4b66(String arg0) {
    return '$arg0 nodes · lowest latency';
  }

  @override
  String get upload_983a55 => 'Upload';

  @override
  String get upload_392181 => 'Upload';

  @override
  String last_synced_arg0_965546(String arg0) {
    return 'Last synced: $arg0';
  }

  @override
  String last_update_failed_arg0_85eb8a(String arg0) {
    return 'Last update failed: $arg0';
  }

  @override
  String get download_db4ce6 => 'Download';

  @override
  String get loading_0afa9b => 'Loading';

  @override
  String get download_install_fe95ce => 'Download & install';

  @override
  String get none_fa470b => 'None';

  @override
  String get unsupported_type_7fa2f2 => 'unsupported type';

  @override
  String get bypass_the_proxy_9cdeaf => 'Bypass the proxy';

  @override
  String get ports_must_be_different_a41763 => 'Ports must be different';

  @override
  String get cannot_be_empty_fedf41 => 'Cannot be empty';

  @override
  String get connect_both_devices_to_the_same_wi_c6a25e =>
      'Connect both devices to the same Wi-Fi: one device shows a QR/link, the other scans or pastes it to restore. Links expire in 5 minutes and work once.';

  @override
  String get strict_dns_9dbdef => 'Strict DNS';

  @override
  String get strict_route_cd6e67 => 'Strict route';

  @override
  String get theme_99fb78 => 'Theme';

  @override
  String get this_transfer_link_is_invalid_or_exp_5feaf7 =>
      'This transfer link is invalid or expired';

  @override
  String get qr_code_d1dfac => 'QR code';

  @override
  String get remote_and_local_timestamps_are_clos_0fb6c7 =>
      'Remote and local timestamps are close; choose which version to keep';

  @override
  String get remote_backup_93d3f2 => 'Remote backup';

  @override
  String get remote_backup_is_newer_timestamp_pol_e338f9 =>
      'Remote backup is newer (timestamp policy)';

  @override
  String get no_remote_backup_yet_uploaded_local_5429f1 =>
      'No remote backup yet; uploaded local configuration';

  @override
  String get no_backup_file_exists_on_the_server_a12e72 =>
      'No backup file exists on the server yet';

  @override
  String get updates_only_while_the_screen_is_on_6812fd =>
      'Updates only while the screen is on';

  @override
  String arg0_proxied_00495f(String arg0) {
    return '$arg0 proxied';
  }

  @override
  String get proxy_selected_apps_only_559534 => 'Proxy selected apps only';

  @override
  String get only_connects_when_you_ask_d1ba60 => 'Only connects when you ask';

  @override
  String get available_only_19cb4f => 'Available only';

  @override
  String get core_binary_still_not_found_d9dbf4 =>
      'Core binary still not found';

  @override
  String get restore_configuration_from_a_json_fi_e5bf0a =>
      'Restore configuration from a JSON file';

  @override
  String get restore_backup_from_webdav_81e74e => 'Restore backup from WebDAV?';

  @override
  String get restore_ec3f63 => 'Restore';

  @override
  String get import_from_another_device_fbcba7 => 'Import from another device';

  @override
  String get import_from_device_4e97c6 => 'Import from device';

  @override
  String get pick_nodes_from_all_subscriptions_adf5e1 =>
      'Pick nodes from all subscriptions';

  @override
  String get proxy_mode_ecb611 => 'Proxy mode';

  @override
  String get restart_as_admin_ae9231 => 'Restart as admin';

  @override
  String get transport_abb6f3 => 'Transport';

  @override
  String get e_g_10_0_0_0_8_e5741d => 'e.g. 10.0.0.0/8';

  @override
  String get e_g_443_or_8000_9000_aa1097 => 'e.g. 443 or 8000:9000';

  @override
  String get e_g_api_example_com_c71560 => 'e.g. ^api\\.example\\.com\$';

  @override
  String get e_g_api_example_com_5c0105 => 'e.g. api.example.com';

  @override
  String get e_g_chrome_exe_6bce60 => 'e.g. chrome.exe';

  @override
  String get e_g_com_tencent_mm_1f95fe => 'e.g. com.tencent.mm';

  @override
  String get e_g_google_5e0d9d => 'e.g. google';

  @override
  String get e_g_openai_com_09b1fc => 'e.g. openai.com';

  @override
  String get e_g_my_streaming_rules_2ba480 => 'e.g. My streaming rules';

  @override
  String get e_g_japan_iplc_01_b13695 => 'e.g. Japan IPLC 01';

  @override
  String get e_g_gaming_ae8744 => 'e.g. Gaming';

  @override
  String get e_g_ai_fast_low_rate_jp_us_auto_b7f044 =>
      'e.g. AI Fast / Low-rate / JP-US Auto';

  @override
  String get e_g_iplc_or_0_2x_ac4017 => 'e.g. IPLC or 0.2x';

  @override
  String get e_g_pin_work_apps_to_japan_b505bd => 'e.g. pin work apps to Japan';

  @override
  String get save_78ee9d => 'Save';

  @override
  String get save_a_json_backup_to_local_files_or_7dd7a8 =>
      'Save a JSON backup to local files or cloud storage';

  @override
  String get save_7921fb => 'Save';

  @override
  String get save_scene_d2ad8d => 'Save scene';

  @override
  String get save_app_rule_23c626 => 'Save app rule';

  @override
  String get save_group_6c41c9 => 'Save group';

  @override
  String get save_rule_a47bb6 => 'Save rule';

  @override
  String get keep_b09c3b => 'Keep';

  @override
  String get restarts_the_vpn_connection_when_cha_76cf87 =>
      'Restarts the VPN connection when changed';

  @override
  String modified_arg0_583aaa(String arg0) {
    return 'Modified: $arg0';
  }

  @override
  String get changing_url_or_fetch_settings_re_fe_4616b7 =>
      'Changing URL or fetch settings re-fetches nodes automatically';

  @override
  String get disable_subscription_1b5c41 => 'Disable subscription';

  @override
  String get let_devices_on_your_lan_use_the_mixe_9c2552 =>
      'Let devices on your LAN use the mixed port';

  @override
  String get allow_lan_4f1432 => 'Allow LAN';

  @override
  String get final_ce9607 => 'Final';

  @override
  String get final_policy_a9685b => 'Final policy';

  @override
  String get global_5075eb => 'Global';

  @override
  String get global_fa0fe5 => 'Global';

  @override
  String get global_mode_e5160a => 'Global mode';

  @override
  String get all_c719bd => 'All';

  @override
  String get public_key_53e474 => 'Public key';

  @override
  String get about_11b2a4 => 'About';

  @override
  String get keyword_21e15b => 'keyword';

  @override
  String get close_3d24bb => 'Close';

  @override
  String get off_4b212d => 'Off';

  @override
  String get closed_cb6b28 => 'closed';

  @override
  String get when_off_open_it_from_diagnostics_co_e55ba9 =>
      'When off, open it from Diagnostics & core only';

  @override
  String get hide_node_on_lock_screen_and_notific_e14a68 =>
      'Hide node on lock screen and notification';

  @override
  String get minimize_to_tray_on_close_6e2cdc => 'Minimize to tray on close';

  @override
  String get memory_usage_d18616 => 'Memory usage';

  @override
  String get payload_is_empty_a347a8 => 'Payload is empty';

  @override
  String get core_abe8de => 'Core';

  @override
  String get core_startup_timed_out_check_activit_7fdfe4 =>
      'Core startup timed out. Check Activity → Logs for details.';

  @override
  String get core_heap_159dcd => 'Core heap';

  @override
  String get core_log_level_733a5b => 'Core log level';

  @override
  String get core_output_667d5d => 'Core output';

  @override
  String get inline_domains_always_active_8b8d40 =>
      'Inline domains (always active)';

  @override
  String get built_in_rules_335793 => 'Built-in rules';

  @override
  String get built_in_rules_off_selection_kept_d62db6 =>
      'Built-in rules off; selection kept';

  @override
  String get built_in_rules_on_8c5325 => 'Built-in rules on';

  @override
  String get conflict_policy_6aa19e => 'Conflict policy';

  @override
  String get conflict_policy_is_set_to_manual_69afdb =>
      'Conflict policy is set to manual';

  @override
  String get conflict_per_app_proxy_is_in_allow_l_81c720 =>
      'Conflict: Per-app proxy is in allow-list mode and this app is not included, so it will not use the VPN.';

  @override
  String get conflict_this_app_bypasses_the_vpn_v_d94e1d =>
      'Conflict: this app bypasses the VPN via Per-app proxy, so this rule will have no effect.';

  @override
  String get destination_62dd85 => 'Destination';

  @override
  String get exit_ip_check_failed_607ae5 => 'Exit IP check failed';

  @override
  String get exit_ip_check_failed_connection_may_f67b53 =>
      'Exit IP check failed: connection may not be established';

  @override
  String get share_this_device_7d8958 => 'Share this device';

  @override
  String get the_share_has_ended_or_was_already_u_04b644 =>
      'The share has ended or was already used';

  @override
  String get share_link_6829e9 => 'Share link';

  @override
  String get share_links_b3da2c => 'Share links';

  @override
  String get link_f7c5c2 => 'link';

  @override
  String get per_app_proxy_3617fe => 'Per-app proxy';

  @override
  String get per_app_allow_list_mode_has_no_apps_0a47ef =>
      'Per-app allow-list mode has no apps selected. Pick at least one app first.';

  @override
  String get routing_94d905 => 'Routing';

  @override
  String get routing_rules_1176b4 => 'Routing & rules';

  @override
  String switch_failed_arg0_31cb58(String arg0) {
    return 'Switch failed: $arg0';
  }

  @override
  String get change_the_filter_or_select_more_app_e2cdd0 =>
      'Change the filter or select more apps';

  @override
  String get switch_node_3d9ca2 => 'Switch node';

  @override
  String snapshot_failed_arg0_b1d90a(String arg0) {
    return 'Snapshot failed: $arg0';
  }

  @override
  String get delete_7a8c3e => 'Delete';

  @override
  String delete_arg0_b17ee5(String arg0) {
    return 'Delete \"$arg0\"?';
  }

  @override
  String get delete_snapshot_768c35 => 'Delete snapshot';

  @override
  String get delete_custom_rule_set_209c63 => 'Delete custom rule-set?';

  @override
  String get delete_node_d10ecd => 'Delete node';

  @override
  String get delete_this_snapshot_ec1251 => 'Delete this snapshot?';

  @override
  String get ongoing_notification_0dc31b => 'Ongoing notification';

  @override
  String get add_to_allow_list_save_f2839a => 'Add to allow-list & save';

  @override
  String get method_de1f05 => 'Method';

  @override
  String get dynamic_keyword_filter_optional_d49cf1 =>
      'Dynamic keyword filter (optional)';

  @override
  String get dynamic_color_234e5b => 'Dynamic color';

  @override
  String get status_and_logs_without_keys_or_node_3a31b5 =>
      'Status and logs, without keys or node credentials';

  @override
  String get value_0d4e9b => 'Value';

  @override
  String get protocol_b0da83 => 'Protocol';

  @override
  String get type_31e4b0 => 'Type';

  @override
  String history_arg0_b7551e(String arg0) {
    return 'History ($arg0)';
  }

  @override
  String get raw_sing_box_outbound_json_14851f => 'Raw sing-box outbound JSON';

  @override
  String get update_available_31cc6f => 'Update available';

  @override
  String new_version_v_arg0_available_919b02(String arg0) {
    return 'New version v$arg0 available';
  }

  @override
  String get cancel_029402 => 'Cancel';

  @override
  String get cancel_download_075830 => 'Cancel download';

  @override
  String get cancel_connection_87feaa => 'Cancel connection';

  @override
  String get only_selected_apps_use_the_proxy_5d25e8 =>
      'Only selected apps use the proxy';

  @override
  String get sync_conflict_541ec2 => 'Sync conflict';

  @override
  String get name_4f8e99 => 'Name';

  @override
  String get name_17ba4d => 'Name';

  @override
  String get name_optional_34306c => 'Name (optional)';

  @override
  String name_arg0_0e4fd6(String arg0) {
    return 'Name: $arg0\n';
  }

  @override
  String get background_162438 => 'Background';

  @override
  String get low_memory_9a3165 => 'Low memory';

  @override
  String get release_ui_in_background_3b681c => 'Release UI in background';

  @override
  String get suffix_d4528a => 'suffix';

  @override
  String get launch_1cac54 => 'Launch';

  @override
  String get snapshots_are_created_at_launch_12_h_78889e =>
      'Snapshots are created at launch (12 h throttle) and before any restore.';

  @override
  String get connect_on_launch_a3e99d => 'Connect on launch';

  @override
  String get launch_455902 => 'Launch';

  @override
  String get enable_binary_rule_set_matching_15e6b3 =>
      'Enable binary rule-set matching';

  @override
  String get enable_subscription_bb4ec5 => 'Enable subscription';

  @override
  String get brand_accent_bb0311 => 'Brand accent';

  @override
  String get scan_from_routa_home_to_import_d9dc69 =>
      'Scan from Routa Home to import';

  @override
  String get add_the_routa_tile_in_quick_settings_b3fd8b =>
      'Add the Routa tile in Quick Settings to connect or disconnect';

  @override
  String region_arg0_2100eb(String arg0) {
    return 'Region · $arg0';
  }

  @override
  String get regions_02db31 => 'REGIONS';

  @override
  String get invalid_url_enter_an_http_s_address_5c32eb =>
      'Invalid URL, enter an http(s) address';

  @override
  String get scene_30372c => 'Scene';

  @override
  String scenes_arg0_arg1_f1ce1b(String arg0, String arg1) {
    return 'Scenes ($arg0/$arg1)';
  }

  @override
  String get scene_name_f302ac => 'Scene name';

  @override
  String get domain_31bb50 => 'domain';

  @override
  String get domain_ip_6a33c4 => 'Domain / IP';

  @override
  String get keywords_cannot_contain_spaces_or_ff4c27 =>
      'Keywords cannot contain spaces or / : ? # @';

  @override
  String get invalid_domain_regular_expression_55bb8f =>
      'Invalid domain regular expression';

  @override
  String get dns_lookup_failed_check_network_or_d_fed1e7 =>
      'DNS lookup failed. Check network or DNS preset.';

  @override
  String get working_dde1d8 => 'Working…';

  @override
  String get backup_sync_7d97f4 => 'Backup & sync';

  @override
  String get backups_strip_the_tailscale_auth_key_53e010 =>
      'Backups strip the Tailscale auth key and WebDAV password; they stay on this device.';

  @override
  String get backup_content_is_invalid_or_corrupt_4db39e =>
      'Backup content is invalid or corrupted';

  @override
  String get backup_file_exceeds_the_size_limit_b1a97a =>
      'Backup file exceeds the size limit';

  @override
  String invalid_backup_arg0_da7274(String arg0) {
    return 'Invalid backup: $arg0';
  }

  @override
  String get note_optional_86142b => 'Note (optional)';

  @override
  String get copy_77a3d4 => 'Copy';

  @override
  String get copy_ip_623850 => 'Copy IP';

  @override
  String get copy_51c518 => 'Copy';

  @override
  String get copy_link_efe73a => 'Copy link';

  @override
  String get copy_server_cdd0d9 => 'Copy server';

  @override
  String get copy_name_3c5cba => 'Copy name';

  @override
  String get copy_url_f83f1f => 'Copy URL';

  @override
  String get copy_link_23ece7 => 'Copy link';

  @override
  String get appearance_ba689f => 'Appearance';

  @override
  String get appearance_language_298fc3 => 'Appearance & language';

  @override
  String get failed_ac788a => 'Failed';

  @override
  String get always_proxy_b3f2ca => 'Always proxy';

  @override
  String get always_reject_9c6bca => 'Always reject';

  @override
  String get always_direct_efa015 => 'Always direct';

  @override
  String get install_1dbf28 => 'Install';

  @override
  String get apk_exceeds_size_limit_962d2c => 'APK exceeds size limit';

  @override
  String get apk_package_name_does_not_match_c20ba6 =>
      'APK package name does not match';

  @override
  String get apk_file_is_missing_4d1c8c => 'APK file is missing';

  @override
  String get invalid_or_corrupted_apk_2decd1 => 'Invalid or corrupted APK';

  @override
  String get apk_checksum_mismatch_e6fbb4 => 'APK checksum mismatch';

  @override
  String get apk_signature_does_not_match_this_ap_fc7ea8 =>
      'APK signature does not match this app';

  @override
  String get done_d9887a => 'Done';

  @override
  String get full_policy_ceabbc => 'Full policy';

  @override
  String get the_complete_policy_lives_in_privacy_087693 =>
      'The complete policy lives in PRIVACY.md at the repository root and is updated with releases.';

  @override
  String get live_activity_491de4 => 'Live activity';

  @override
  String get live_traffic_title_2f8a1c => 'Live traffic';

  @override
  String get network_detection_title_7b3d4e => 'Network detection';

  @override
  String get memory_info_title_9c1e2d => 'Memory';

  @override
  String get speed_6465b2 => 'Speed';

  @override
  String get password_35f7ff => 'Password';

  @override
  String get password_stored_locally_only_2a4b62 =>
      'Password (stored locally only)';

  @override
  String get point_at_a_subscription_or_node_qr_c_aea5b4 =>
      'Point at a subscription or node QR code';

  @override
  String get the_other_device_fetched_the_backup_0d19c8 =>
      'The other device fetched the backup and will ask to restore.';

  @override
  String get import_2b96bb => 'Import';

  @override
  String imported_arg0_0b8e4d(String arg0) {
    return 'Imported $arg0';
  }

  @override
  String get import_backup_c0012e => 'Import backup';

  @override
  String get paste_backup_json_37292c => 'Paste backup JSON';

  @override
  String get import_nodes_config_c8cc1e => 'Import nodes / config';

  @override
  String get import_736c01 => 'Import';

  @override
  String get import_subscription_9644e0 => 'Import subscription';

  @override
  String get import_a_subscription_to_switch_line_0c05af =>
      'Import a subscription to switch lines';

  @override
  String get import_a_subscription_to_bind_region_8d3924 =>
      'Import a subscription to bind region groups or specific nodes.';

  @override
  String get import_a_subscription_or_create_a_gr_0fab7b =>
      'Import a subscription or create a group';

  @override
  String get export_5391de => 'Export';

  @override
  String get export_backup_1b0b8d => 'Export backup';

  @override
  String export_failed_arg0_1d063b(String arg0) {
    return 'Export failed: $arg0';
  }

  @override
  String get export_logs_2b7388 => 'Export logs';

  @override
  String exported_arg0_cd26e1(String arg0) {
    return 'Exported: $arg0';
  }

  @override
  String get export_diagnostic_logs_6f68bd => 'Export diagnostic logs';

  @override
  String get export_backup_5b5902 => 'Export backup';

  @override
  String arg0_nodes_will_be_removed_98e937(String arg0) {
    return '$arg0 nodes will be removed.';
  }

  @override
  String get no_update_feed_url_configured_4150c2 =>
      'No update feed URL configured';

  @override
  String get lan_qr_transfer_52f9ad => 'LAN · QR transfer';

  @override
  String get share_over_lan_8cd285 => 'Share over LAN';

  @override
  String get uploaded_to_webdav_3c200c => 'Uploaded to WebDAV';

  @override
  String get configuration_restored_from_backup_b59ed4 =>
      'Configuration restored from backup';

  @override
  String get running_elevated_bundled_wintun_56ed8c =>
      'Running elevated (bundled Wintun)';

  @override
  String get off_82f37d => 'Off';

  @override
  String disabled_arg0_nodes_6897c5(String arg0) {
    return 'Disabled · $arg0 nodes';
  }

  @override
  String get the_last_200_closed_connections_stay_9698e6 =>
      'The last 200 closed connections stay here for quick rules';

  @override
  String get off_built_in_apps_are_not_added_auto_512751 =>
      'Off; built-in apps are not added automatically';

  @override
  String switched_to_arg0_f51780(String arg0) {
    return 'Switched to $arg0';
  }

  @override
  String switched_to_arg0_c1b3ac(String arg0) {
    return 'Switched to $arg0';
  }

  @override
  String get switched_to_this_test_url_ae5b48 => 'Switched to this test URL';

  @override
  String get local_snapshot_created_48c1ce => 'Local snapshot created';

  @override
  String get test_url_removed_1e5db9 => 'Test URL removed';

  @override
  String get custom_rule_set_removed_6f3cab => 'Custom rule-set removed';

  @override
  String node_arg0_removed_43274a(String arg0) {
    return 'Node $arg0 removed';
  }

  @override
  String get group_deleted_2baea1 => 'Group deleted';

  @override
  String get subscription_removed_337f96 => 'Subscription removed';

  @override
  String added_arg0_built_in_apps_a84583(String arg0) {
    return 'Added $arg0 built-in apps';
  }

  @override
  String all_arg0_installed_built_in_apps_inc_ada648(String arg0) {
    return 'All $arg0 installed built-in apps included';
  }

  @override
  String get download_cancelled_54dcd4 => 'Download cancelled';

  @override
  String get already_in_sync_96c86c => 'Already in sync';

  @override
  String get on_b305d5 => 'On';

  @override
  String copied_arg0_lines_2945ef(String arg0) {
    return 'Copied $arg0 lines';
  }

  @override
  String copied_arg0_f87cbb(String arg0) {
    return 'Copied $arg0';
  }

  @override
  String get exit_ip_copied_eb2e6c => 'Exit IP copied';

  @override
  String get subscription_link_copied_670600 => 'Subscription link copied';

  @override
  String get config_copied_c344b5 => 'Config copied';

  @override
  String get link_copied_8953e8 => 'Link copied';

  @override
  String imported_arg0_arg1_arg2_nodes_arg3_a_8ca514(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
    String arg4,
  ) {
    return 'Imported \"$arg0\" · $arg1 · $arg2 nodes$arg3$arg4';
  }

  @override
  String get backup_exported_07a4df => 'Backup exported';

  @override
  String get diagnostic_logs_exported_e279d0 => 'Diagnostic logs exported';

  @override
  String exported_arg0_4e2a01(String arg0) {
    return 'Exported: $arg0';
  }

  @override
  String added_arg0_to_arg1_502fe6(String arg0, String arg1) {
    return 'Added $arg0 to \"$arg1\"';
  }

  @override
  String core_detected_arg0_dbf512(String arg0) {
    return 'Core detected $arg0';
  }

  @override
  String created_group_arg0_a12e6e(String arg0) {
    return 'Created group \"$arg0\"';
  }

  @override
  String get you_are_up_to_date_e063c4 => 'You are up to date';

  @override
  String get refresh_paused_the_list_is_frozen_15f48b =>
      'Refresh paused — the list is frozen';

  @override
  String updated_arg0_subscriptions_6d5a50(String arg0) {
    return 'Updated $arg0 subscriptions';
  }

  @override
  String updated_arg0_arg1_nodes_951851(String arg0, String arg1) {
    return 'Updated \"$arg0\" · $arg1 nodes';
  }

  @override
  String node_arg0_updated_8676cb(String arg0) {
    return 'Node $arg0 updated';
  }

  @override
  String updated_group_arg0_9601e6(String arg0) {
    return 'Updated group \"$arg0\"';
  }

  @override
  String added_arg0_arg1_arg2_nodes_arg3_b4d7c1(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  ) {
    return 'Added \"$arg0\" · $arg1 · $arg2 nodes$arg3';
  }

  @override
  String get test_url_added_and_selected_99c8ff =>
      'Test URL added and selected';

  @override
  String node_arg0_added_5c8f2f(String arg0) {
    return 'Node $arg0 added';
  }

  @override
  String rule_added_arg0_arg1_252f6b(String arg0, String arg1) {
    return 'Rule added: $arg0 → $arg1';
  }

  @override
  String get cleared_manual_apps_built_in_apps_ke_5165d5 =>
      'Cleared manual apps; built-in apps kept';

  @override
  String get uploaded_local_configuration_to_the_30836b =>
      'Uploaded local configuration to the server';

  @override
  String get cached_bf4c60 => 'Cached';

  @override
  String app_rule_set_arg0_arg1_6b7004(String arg0, String arg1) {
    return 'App rule set: $arg0 → $arg1';
  }

  @override
  String get system_installer_launched_tap_reinst_cf44a8 =>
      'System installer launched. Tap reinstall if it did not appear.';

  @override
  String get demo_data_loaded_ui_and_routing_prev_c36f6e =>
      'Demo data loaded: UI and routing preview only, nodes are not connectable';

  @override
  String get expired_03fd90 => 'Expired';

  @override
  String get connected_863545 => 'Connected';

  @override
  String get connected_for_bee746 => 'Connected for';

  @override
  String get selected_c2fef0 => 'Selected';

  @override
  String arg0_selected_a7b8fc(String arg0) {
    return '$arg0 selected';
  }

  @override
  String arg0_apps_selected_4fede6(String arg0) {
    return '$arg0 apps selected';
  }

  @override
  String exit_set_arg0_dd4c2a(String arg0) {
    return 'Exit set: $arg0';
  }

  @override
  String get app_724710 => 'app';

  @override
  String get app_process_rule_runtime_d7799e => 'App/process rule (runtime)';

  @override
  String get app_rule_9387fa => 'App rule';

  @override
  String get per_app_177110 => 'Per-app';

  @override
  String get per_app_routing_4a659c => 'Per-app routing';

  @override
  String get per_app_rule_791e44 => 'Per-app rule';

  @override
  String get package_name_585139 => 'Package name';

  @override
  String get app_total_9f590f => 'App total';

  @override
  String get app_updates_e08dff => 'App updates';

  @override
  String get app_process_memory_fa0d39 => 'App process memory';

  @override
  String failed_to_apply_config_arg0_03e53f(String arg0) {
    return 'Failed to apply config: $arg0';
  }

  @override
  String get latency_f72801 => 'Latency';

  @override
  String get lowest_latency_a84bdf => 'Lowest latency';

  @override
  String get launch_at_startup_23aa43 => 'Launch at startup';

  @override
  String get rules_scenes_and_groups_referencing_7cf482 =>
      'Rules, scenes and groups referencing this node will fall back.';

  @override
  String get references_will_fall_back_to_default_b17145 =>
      'References will fall back to default proxy.';

  @override
  String get scenes_referencing_it_will_be_unboun_4bfa17 =>
      'Scenes referencing it will be unbound.';

  @override
  String get add_to_scene_82a7a9 => 'Add to scene';

  @override
  String get per_app_routing_requires_android_10_b5fa39 =>
      'Per-app routing requires Android 10+';

  @override
  String get per_app_routing_requires_android_10_7b6446 =>
      'Per-app routing requires Android 10+. The bundled core cannot resolve app ownership on this device.';

  @override
  String current_v_arg0_tap_to_check_245808(String arg0) {
    return 'Current v$arg0 · tap to check';
  }

  @override
  String get currently_used_29b40f => 'Currently used';

  @override
  String get exit_56f436 => 'Exit';

  @override
  String matches_arg0_nodes_right_now_2f9aed(String arg0) {
    return 'Matches $arg0 nodes right now';
  }

  @override
  String get in_app_install_is_not_supported_on_t_f03d3a =>
      'In-app install is not supported on this platform';

  @override
  String get high_latency_consider_switching_52281f =>
      'High latency · consider switching';

  @override
  String remote_arg0_direct_arg1_1e82fd(String arg0, String arg1) {
    return 'Remote: $arg0 · Direct: $arg1';
  }

  @override
  String get current_configuration_will_be_replac_70e61c =>
      'Current configuration will be replaced.';

  @override
  String get setup_07762e => 'Setup';

  @override
  String get quick_rule_b3a2a1 => 'Quick rule';

  @override
  String get quick_settings_tile_cb1c96 => 'Quick Settings tile';

  @override
  String get dismiss_ee052c => 'Dismiss';

  @override
  String get restore_649524 => 'Restore';

  @override
  String get a_local_snapshot_is_saved_before_res_b96e40 =>
      'A local snapshot is saved before restoring the remote backup.';

  @override
  String get restore_backup_0b7086 => 'Restore backup?';

  @override
  String get restore_lan_backup_160421 => 'Restore LAN backup?';

  @override
  String get restore_snapshot_c8eecd => 'Restore snapshot';

  @override
  String get restore_this_snapshot_ccd303 => 'Restore this snapshot?';

  @override
  String get or_paste_the_share_link_981cfc => 'Or paste the share link';

  @override
  String get resolve_all_domains_through_remote_d_fce8f2 =>
      'Resolve all domains through Remote DNS; do not use Direct DNS for .cn / China domains';

  @override
  String get every_app_follows_the_routing_rules_7f5c9e =>
      'Every app follows the routing rules';

  @override
  String get selected_apps_skip_the_proxy_1c672e =>
      'Selected apps skip the proxy';

  @override
  String get add_node_manually_a7d8f6 => 'Add node manually';

  @override
  String get restore_by_pasting_json_manually_36a535 =>
      'Restore by pasting JSON manually';

  @override
  String get manual_nodes_6fa609 => 'Manual nodes';

  @override
  String get manual_selector_054157 => 'Manual (Selector)';

  @override
  String get open_release_page_f3b68c => 'Open release page';

  @override
  String get connect_automatically_when_the_app_o_4ef19f =>
      'Connect automatically when the app opens';

  @override
  String get extended_network_tailscale_91df20 =>
      'Extended network · Tailscale';

  @override
  String get scan_qr_code_d1f5f2 => 'Scan QR code';

  @override
  String get qr_scan_c8f4b9 => 'QR scan';

  @override
  String get share_node_9006dd => 'Share node';

  @override
  String get scan_qr_d88d71 => 'Scan QR';

  @override
  String get scan_to_import_5cc38b => 'Scan to import';

  @override
  String get qr_scanning_is_android_only_for_now_f0108a =>
      'QR scanning is Android-only for now';

  @override
  String get fetch_settings_optional_a3c5f7 => 'Fetch settings (optional)';

  @override
  String get reject_a0c538 => 'Reject';

  @override
  String get specific_node_21ea45 => 'Specific node';

  @override
  String specific_node_arg0_bcd62f(String arg0) {
    return 'SPECIFIC NODE ($arg0)';
  }

  @override
  String get include_regions_dynamically_2dcc6a =>
      'Include regions dynamically';

  @override
  String per_app_rule_arg0_be2b52(String arg0) {
    return 'Per-app rule: $arg0…';
  }

  @override
  String get sort_baa3d0 => 'Sort';

  @override
  String get accept_routes_b1dc0f => 'Accept routes';

  @override
  String get accept_subnet_routes_advertised_by_t_58c387 =>
      'Accept subnet routes advertised by tailnet peers';

  @override
  String get notes_099295 => 'Notes';

  @override
  String get search_installed_app_or_package_58beb1 =>
      'Search installed app or package';

  @override
  String get search_apps_6039dc => 'Search apps';

  @override
  String get search_logs_318d0b => 'Search logs';

  @override
  String get search_nodes_regions_groups_83e2e9 =>
      'Search nodes / regions / groups';

  @override
  String get search_node_server_protocol_559633 =>
      'Search node / server / protocol';

  @override
  String get search_subscriptions_groups_nodes_eecbc5 =>
      'Search subscriptions / groups / nodes';

  @override
  String get base64_sing_box_clash_provider_vless_0e3edf =>
      'Base64 · sing-box · Clash · Provider · VLESS · TUIC';

  @override
  String get any_remote_binary_srs_rule_set_it_wi_fba32f =>
      'Any remote binary .srs rule-set; it will be downloaded and can be bound to scenes.';

  @override
  String get failover_fallback_8af2dc => 'Failover (Fallback)';

  @override
  String get data_updates_33d8ba => 'Data & updates';

  @override
  String get file_858dbb => 'File';

  @override
  String get the_selected_file_is_empty_23576a => 'The selected file is empty';

  @override
  String get backup_files_52a0a3 => 'Backup files';

  @override
  String get close_d3c4e4 => 'Close';

  @override
  String get disconnecting_539b35 => 'Disconnecting…';

  @override
  String get stopping_19f98f => 'Stopping…';

  @override
  String get close_all_32d073 => 'Close all';

  @override
  String get disconnect_58cb3b => 'Disconnect';

  @override
  String get new_1b7a56 => 'New';

  @override
  String get new_scene_f0d5e0 => 'New scene';

  @override
  String get new_scene_card_266840 => 'New scene card';

  @override
  String get new_app_rule_d74fa5 => 'New app rule';

  @override
  String get new_custom_node_group_3449ef => 'New custom node group';

  @override
  String get new_rule_1b0ced => 'New rule';

  @override
  String get new_group_517627 => 'New group';

  @override
  String get no_matching_history_f2110f => 'No matching history';

  @override
  String get no_matching_nodes_517f49 => 'No matching nodes';

  @override
  String get no_matches_2fdc89 => 'No matches';

  @override
  String get unable_to_open_camera_check_camera_p_6f98db =>
      'Unable to open camera. Check camera permission.';

  @override
  String get unable_to_open_system_vpn_settings_a4fa6c =>
      'Unable to open system VPN settings';

  @override
  String get app_storage_is_unavailable_3f4f15 => 'App storage is unavailable';

  @override
  String get could_not_launch_the_system_installe_68cd72 =>
      'Could not launch the system installer';

  @override
  String get no_account_no_telemetry_no_ads_b23199 =>
      'No account · No telemetry · No ads';

  @override
  String get no_telemetry_local_only_data_permiss_769d76 =>
      'No telemetry · local-only data · permissions';

  @override
  String get no_telemetry_stored_on_your_device_730dd8 =>
      'No telemetry · Stored on your device';

  @override
  String logs_arg0_d726dd(String arg0) {
    return 'Logs ($arg0)';
  }

  @override
  String get newest_wins_87bb58 => 'Newest wins';

  @override
  String get show_routa_3e4c96 => 'Show Routa';

  @override
  String get show_ip_526b27 => 'Show IP';

  @override
  String show_more_arg0_left_e9ba35(String arg0) {
    return 'Show more ($arg0 left)';
  }

  @override
  String get show_system_apps_10143a => 'Show system apps';

  @override
  String get smart_sync_3424a9 => 'Smart sync';

  @override
  String get pause_298b17 => 'Pause';

  @override
  String get no_matching_nodes_82d315 => 'No matching nodes';

  @override
  String get no_connection_history_1ca47c => 'No connection history';

  @override
  String get no_nodes_yet_b3a39c => 'No nodes yet';

  @override
  String get no_logs_a7a14b => 'No logs';

  @override
  String get no_release_notes_provided_d7b40a => 'No release notes provided';

  @override
  String get no_local_snapshots_yet_c90aaa => 'No local snapshots yet';

  @override
  String get no_connections_405d1f => 'No connections';

  @override
  String get no_custom_rules_4f8bee => 'No custom rules';

  @override
  String get no_subscriptions_f47d03 => 'No subscriptions';

  @override
  String get more_596bbd => 'More';

  @override
  String get update_7b0944 => 'Update';

  @override
  String get updates_about_f96fc3 => 'Updates & about';

  @override
  String get update_all_subscriptions_a37e3b => 'Update all subscriptions';

  @override
  String update_failed_arg0_c53be5(String arg0) {
    return 'Update failed: $arg0';
  }

  @override
  String get update_failed_no_supported_nodes_18e4a8 =>
      'Update failed: no supported nodes';

  @override
  String updated_arg0_failed_arg1_b7d60b(String arg0, String arg1) {
    return 'Updated $arg0, failed $arg1';
  }

  @override
  String get update_feed_response_too_large_d75862 =>
      'Update feed response too large';

  @override
  String get update_feed_url_16d122 => 'Update feed URL';

  @override
  String get invalid_update_feed_url_2ee9f2 => 'Invalid update feed URL';

  @override
  String get update_feed_has_no_version_5844a4 => 'Update feed has no version';

  @override
  String update_feed_returned_http_arg0_33f555(String arg0) {
    return 'Update feed returned HTTP $arg0';
  }

  @override
  String get update_feed_response_is_invalid_4aaedf =>
      'Update feed response is invalid';

  @override
  String get update_b10f3f => 'Update';

  @override
  String get what_s_new_b04d28 => 'What\'s new';

  @override
  String new_v_arg0_21c342(String arg0) {
    return 'New v$arg0';
  }

  @override
  String get server_08d0e9 => 'Server';

  @override
  String get server_8021ae => 'server';

  @override
  String server_returned_http_arg0_320c42(String arg0) {
    return 'Server returned HTTP $arg0';
  }

  @override
  String get routa_core_exe_not_found_72720c => 'routa-core.exe not found';

  @override
  String get core_binary_routa_core_exe_not_found_1ff912 =>
      'Core binary routa-core.exe not found.';

  @override
  String get vpn_permission_denied_please_approve_06fa2b =>
      'VPN permission denied. Please approve the system prompt to connect.';

  @override
  String get elevation_cancelled_tun_stays_off_8730ed =>
      'Elevation cancelled; TUN stays off';

  @override
  String get no_installed_built_in_apps_found_a30bd1 =>
      'No installed built-in apps found';

  @override
  String get no_subscription_3e830d => 'No subscription';

  @override
  String get unknown_be6df2 => 'Unknown';

  @override
  String get remote_a0867d => 'Remote';

  @override
  String get not_set_e6d99b => 'Not set';

  @override
  String get not_set_switch_logs_level_to_info_to_94a1a1 =>
      'Not set (switch Logs level to Info to see the login URL)';

  @override
  String get disconnected_2bdc29 => 'Disconnected';

  @override
  String get idle_115ad3 => 'Idle';

  @override
  String get not_configured_0ece3a => 'Not configured';

  @override
  String get what_to_do_when_local_and_remote_dif_37a212 =>
      'What to do when local and remote differ';

  @override
  String get local_first_no_usage_data_is_sent_by_335130 =>
      'Local-first. No usage data is sent by default.';

  @override
  String get local_address_3fbb2d => 'Local address';

  @override
  String get locally_imported_subscriptions_canno_a2de45 =>
      'Locally imported subscriptions cannot be refreshed';

  @override
  String get this_device_78bcaf => 'This device';

  @override
  String get local_58cd7c => 'Local';

  @override
  String get local_backup_is_newer_uploaded_to_th_318ce6 =>
      'Local backup is newer; uploaded to the server';

  @override
  String get local_ports_core_4df8a0 => 'Local ports & core';

  @override
  String get local_port_is_already_in_use_change_dd1d3a =>
      'Local port is already in use. Change the mixed or Clash API port in Settings.';

  @override
  String get local_snapshots_db9ca3 => 'Local snapshots';

  @override
  String arg0_installed_arg1_selected_7dc111(String arg0, String arg1) {
    return '$arg0 installed, $arg1 selected';
  }

  @override
  String get session_383bf7 => 'Session';

  @override
  String get permissions_serve_specific_features_a26a69 =>
      'Permissions serve specific features';

  @override
  String source_arg0_63e125(String arg0) {
    return 'Source: $arg0\n';
  }

  @override
  String get active_connections_history_and_live_ddb161 =>
      'Active connections, history and live logs';

  @override
  String get view_config_b01c77 => 'View config';

  @override
  String get validation_failed_4c3da0 => 'Validation failed';

  @override
  String get failed_to_verify_apk_463c26 => 'Failed to verify APK';

  @override
  String get validation_passed_17ae06 => 'Validation passed';

  @override
  String get validate_config_9fad49 => 'Validate config';

  @override
  String get invalid_dns_use_https_tls_quic_udp_t_7af525 =>
      'Invalid DNS: use https:// / tls:// / quic:// / udp:// / tcp:// / IP[:port] / system';

  @override
  String get check_for_updates_e34a4a => 'Check for updates';

  @override
  String get update_check_timed_out_695fde => 'Update check timed out';

  @override
  String get check_whether_the_generated_config_i_a2af8a =>
      'Check whether the generated config is valid';

  @override
  String get test_5da0ed => 'Test';

  @override
  String get check_core_dns_connectivity_exit_ip_9cb18a =>
      'Check core, DNS, connectivity, exit IP and active node latency';

  @override
  String get detect_exit_ip_b5fde7 => 'Detect exit IP';

  @override
  String get checking_exit_ip_7e3f1a => 'Checking exit IP…';

  @override
  String get clipboard_subscription_detected_301293 =>
      'Clipboard subscription detected';

  @override
  String get mode_980649 => 'Mode';

  @override
  String get regex_4f18ab => 'regex';

  @override
  String get downloading_ada843 => 'Downloading…';

  @override
  String get matching_installed_apps_98aaf4 => 'Matching installed apps…';

  @override
  String get establishing_tunnel_tap_to_cancel_887ba2 =>
      'Establishing tunnel · tap to cancel';

  @override
  String get disconnecting_ff2ad0 => 'Disconnecting…';

  @override
  String get closing_tunnel_8ad463 => 'Closing tunnel…';

  @override
  String get verifying_package_eea0ec => 'Verifying package…';

  @override
  String get checking_0ce063 => 'Checking…';

  @override
  String get checking_core_dns_connectivity_and_a_158edb =>
      'Checking core, DNS, connectivity and active node…';

  @override
  String get connecting_765ae9 => 'Connecting…';

  @override
  String get node_hostname_in_tailnet_c2a24f => 'Node hostname in tailnet';

  @override
  String get every_12_h_2430f3 => 'Every 12 h';

  @override
  String get every_24_h_9410bf => 'Every 24 h';

  @override
  String get at_most_once_per_24_h_requires_a_fee_8f4349 =>
      'At most once per 24 h, requires a feed URL';

  @override
  String get every_3_days_6952a0 => 'Every 3 days';

  @override
  String get every_6_h_ab7a38 => 'Every 6 h';

  @override
  String every_arg0_h_128e9c(String arg0) {
    return 'Every $arg0 h';
  }

  @override
  String get ask_me_c43ee0 => 'Ask me';

  @override
  String get no_matching_apps_b81def => 'No matching apps';

  @override
  String get no_matching_node_or_group_a11519 => 'No matching node or group';

  @override
  String get no_apps_to_show_60b12c => 'No apps to show';

  @override
  String get no_remote_subscriptions_to_update_7d8fbf =>
      'No remote subscriptions to update';

  @override
  String get activity_logs_324fb4 => 'Activity & logs';

  @override
  String active_arg0_d1eafd(String arg0) {
    return 'Active ($arg0)';
  }

  @override
  String get connections_eb1cec => 'Connections';

  @override
  String get light_4bc350 => 'Light';

  @override
  String get test_9ef8ea => 'Test';

  @override
  String get test_delay_0289c8 => 'Test delay';

  @override
  String get test_all_node_latencies_c40388 => 'Test all node latencies';

  @override
  String get test_88e146 => 'Test';

  @override
  String get ping_23b7f3 => 'Ping';

  @override
  String get testing_9f705e => 'Testing…';

  @override
  String get test_all_527b74 => 'Test all';

  @override
  String get latency_test_urls_585712 => 'Latency test URLs';

  @override
  String get test_urls_666aa2 => 'Test URLs';

  @override
  String get test_auto_select_dns_71ab89 => 'Test & auto-select DNS';

  @override
  String get measure_tcp_latency_of_presets_and_p_349224 =>
      'Measure TCP latency of presets and pick the fastest; custom DNS is kept';

  @override
  String get dark_be475f => 'Dark';

  @override
  String get mixed_port_14ba2a => 'Mixed port';

  @override
  String get add_22e278 => 'Add';

  @override
  String get add_url_0f7933 => 'Add URL';

  @override
  String get add_download_c34429 => 'Add & download';

  @override
  String get add_test_url_116771 => 'Add test URL';

  @override
  String get add_custom_srs_f02afd => 'Add custom .srs';

  @override
  String get add_custom_rule_set_8608f1 => 'Add custom rule-set';

  @override
  String get add_node_d81739 => 'Add node';

  @override
  String get add_rule_f4d381 => 'Add rule';

  @override
  String get rule_match_conditions_3f8a1c => 'Match conditions';

  @override
  String get rule_add_condition_7c2d4e => 'Add condition';

  @override
  String get rule_remove_condition_9b1e6f => 'Remove condition';

  @override
  String get rule_condition_logic_hint_4d8a2b =>
      'Different condition types must all match; multiple values of the same type are OR.';

  @override
  String get rule_at_least_one_condition_6f3c9d =>
      'Enter at least one match condition.';

  @override
  String get rule_legacy_port_condition_2e7b5a => 'Port (legacy)';

  @override
  String get choose_subscription_or_group_8a4f1c =>
      'Choose subscription or group';

  @override
  String get subscriptions_section_5c2d9e => 'Subscriptions';

  @override
  String get search_subscription_or_group_9d3e1a =>
      'Search subscriptions / groups';

  @override
  String get add_subscription_6c35d6 => 'Add subscription';

  @override
  String get clear_ded32a => 'Clear';

  @override
  String get clear_history_04877b => 'Clear history';

  @override
  String get clear_ee45e4 => 'Clear';

  @override
  String get clear_f6a352 => 'Clear';

  @override
  String get change_c6d2f0 => 'Change';

  @override
  String get tap_to_choose_a_node_0f5385 => 'Tap to choose a node';

  @override
  String get config_validation_failed_open_settin_2e02af =>
      'Config validation failed. Open Settings → Validate config for details.';

  @override
  String get use_remote_8bdcbd => 'Use remote';

  @override
  String get on_the_other_device_use_backup_sync_2514ab =>
      'On the other device use Backup & sync → Import from device to scan or paste this link:';

  @override
  String get username_5cc1ad => 'Username';

  @override
  String get username_optional_7f6a02 => 'Username (optional)';

  @override
  String get keep_local_78e4fd => 'Keep local';

  @override
  String get core_picks_the_lowest_latency_node_0732fc =>
      'Core picks the lowest-latency node';

  @override
  String get interface_automation_62d515 => 'Interface & automation';

  @override
  String get language_a5760f => 'Language';

  @override
  String get auto_detect_when_empty_58fbb7 => 'Auto-detect when empty';

  @override
  String get start_minimized_in_tray_on_login_d4e718 =>
      'Start minimized in tray on login';

  @override
  String get reject_the_connection_edff56 => 'Reject the connection';

  @override
  String get direct_70d485 => 'Direct';

  @override
  String get direct_dns_0c3215 => 'Direct DNS';

  @override
  String direct_dns_arg0_arg1_ms_b4c4ea(String arg0, String arg1) {
    return 'Direct DNS: $arg0 $arg1 ms';
  }

  @override
  String get direct_d8d734 => 'Direct';

  @override
  String get direct_mode_350877 => 'Direct mode';

  @override
  String get an_identical_rule_already_exists_dd2c68 =>
      'An identical rule already exists';

  @override
  String get ok_f3ed8c => 'OK';

  @override
  String get confirm_c9299f => 'Confirm';

  @override
  String get demo_5276ee => 'Demo';

  @override
  String get demo_data_6a3ff2 => 'Demo data';

  @override
  String get demo_nodes_offline_e3ba1c => 'Demo nodes (offline)';

  @override
  String get demo_subscription_already_exists_b3bf4c =>
      'Demo subscription already exists';

  @override
  String get prevent_apps_from_bypassing_the_vpn_46d686 =>
      'Prevent apps from bypassing the VPN (strict_route)';

  @override
  String get private_key_685729 => 'Private key';

  @override
  String get remove_from_bypass_save_4ec2d4 => 'Remove from bypass & save';

  @override
  String get later_71deea => 'Later';

  @override
  String get snapshot_now_a2fbd8 => 'Snapshot now';

  @override
  String get port_9c2863 => 'Port';

  @override
  String get port_23272b => 'port';

  @override
  String port_arg0_arg1_0e2691(String arg0, String arg1) {
    return 'Port ($arg0–$arg1)';
  }

  @override
  String get port_must_be_443_or_8000_9000_0b3dbe =>
      'Port must be 443 or 8000:9000';

  @override
  String get port_must_be_1_65535_2dafd9 => 'Port must be 1–65535';

  @override
  String get waiting_link_is_valid_for_5_minutes_9a8a47 =>
      'Waiting… Link is valid for 5 minutes and single-use.';

  @override
  String get filter_host_rule_node_3548b4 => 'Filter host / rule / node';

  @override
  String get filter_nodes_or_subscription_5311ca =>
      'Filter nodes or subscription';

  @override
  String get manage_all_nodes_subscriptions_629c6f =>
      'Manage all nodes & subscriptions';

  @override
  String get type_645adb => 'Type';

  @override
  String get paste_3ac5c3 => 'Paste';

  @override
  String get paste_file_9f4016 => 'Paste / File';

  @override
  String get paste_json_backup_8b8ff1 => 'Paste JSON backup…';

  @override
  String get paste_a_previously_exported_json_bac_07d022 =>
      'Paste a previously exported JSON backup. A snapshot of the current state is saved first.';

  @override
  String get paste_backup_json_f8a9b4 => 'Paste backup JSON';

  @override
  String get system_vpn_settings_c75427 => 'System VPN settings';

  @override
  String get system_proxy_794ba6 => 'System proxy';

  @override
  String get system_shortcuts_ded496 => 'System shortcuts';

  @override
  String get proxies_05d7a6 => 'Proxies';

  @override
  String arg0_bypassed_dc32e5(String arg0) {
    return '$arg0 bypassed';
  }

  @override
  String get bypass_selected_apps_5d5446 => 'Bypass selected apps';

  @override
  String get resume_26df87 => 'Resume';

  @override
  String get edit_bfb34d => 'Edit';

  @override
  String get edit_name_url_cf042f => 'Edit name & URL';

  @override
  String get edit_scene_card_26a1f3 => 'Edit scene card';

  @override
  String get edit_node_6b35b5 => 'Edit node';

  @override
  String get edit_group_57d305 => 'Edit group';

  @override
  String get edit_node_group_809808 => 'Edit node group';

  @override
  String get group_kind_section_5a1c7e => 'Group type';

  @override
  String get group_kind_selector_desc_2b4d6f =>
      'Orders members as selected for explicit control.';

  @override
  String get group_kind_urltest_desc_7e9a1c =>
      'Automatically picks the member with the lowest latency.';

  @override
  String get group_kind_fallback_desc_4c6f8b =>
      'Uses members in order and fails over when one becomes unavailable.';

  @override
  String get group_dynamic_section_3f8d2a => 'Dynamic members';

  @override
  String get group_dynamic_hint_9c4e1b =>
      'Keyword or regions add matching nodes automatically and merge with manually picked nodes.';

  @override
  String get group_pick_nodes_hint_6a2d7c =>
      'Tap a node to toggle it; search filters the list without clearing selections.';

  @override
  String get select_all_1c7e9a => 'Select all';

  @override
  String get edit_rule_8fc6c7 => 'Edit rule';

  @override
  String get edit_subscription_f6de46 => 'Edit subscription';

  @override
  String get missing_a22b4f => 'Missing';

  @override
  String get missing_server_acbe43 => 'missing server';

  @override
  String get network_check_58441d => 'Network check';

  @override
  String get network_error_cannot_reach_the_serve_839436 =>
      'Network error: cannot reach the server';

  @override
  String network_error_arg0_2fa645(String arg0) {
    return 'Network error: $arg0';
  }

  @override
  String get auto_214d40 => 'Rule';

  @override
  String get auto_select_ee3d97 => 'Auto select';

  @override
  String get auto_select_urltest_533009 => 'Auto select (URLTest)';

  @override
  String get automation_8d960c => 'Startup & power';

  @override
  String get power_saver_section_5e2a1c => 'Battery';

  @override
  String get power_saver_title_3a9c1d => 'One-tap power saver';

  @override
  String get power_saver_subtitle_8f4b2e =>
      'Pauses background live monitoring, auto-refresh and slows polling; on Android it also releases the UI process after backgrounding while connected to free memory. It never disconnects the VPN or slows the proxy; reopening reloads the UI.';

  @override
  String get power_saver_active_6d1e7f => 'Power saver on';

  @override
  String get auto_check_for_updates_9f2fd1 => 'Auto check for updates';

  @override
  String get auto_mode_c9bc16 => 'Auto mode';

  @override
  String get auto_select_f70f0b => 'Auto select';

  @override
  String get auto_rule_5507cc => 'Auto (Rule)';

  @override
  String get custom_2fc91a => 'Custom';

  @override
  String get custom_direct_dns_1ae883 => 'Custom direct DNS';

  @override
  String get custom_groups_c8726a => 'CUSTOM GROUPS';

  @override
  String get custom_rule_0ae27e => 'Custom rule';

  @override
  String custom_rules_arg0_arg1_0e3ac8(String arg0, String arg1) {
    return 'Custom rules ($arg0/$arg1)';
  }

  @override
  String get custom_remote_dns_463dd0 => 'Custom remote DNS';

  @override
  String get node_b85017 => 'Node';

  @override
  String get node_name_311d55 => 'Node name';

  @override
  String get name_2ca1a7 => 'name';

  @override
  String get group_d22ea7 => 'Group';

  @override
  String get groups_c1a323 => 'Groups';

  @override
  String group_arg0_0c7098(String arg0) {
    return 'Group · $arg0';
  }

  @override
  String get group_name_e20c6a => 'Group name';

  @override
  String nodes_arg0_matches_85cc1c(String arg0) {
    return 'Nodes ($arg0 matches)';
  }

  @override
  String get nodes_top_12_by_latency_search_for_a_969d99 =>
      'Nodes (top 12 by latency, search for all)';

  @override
  String range_arg0_arg1_d221b6(String arg0, String arg1) {
    return 'Range: $arg0–$arg1';
  }

  @override
  String get form_ae37a4 => 'Form';

  @override
  String get rule_sets_srs_4698e1 => 'Rule-sets (.srs)';

  @override
  String get rule_sets_srs_bba75a => 'Rule-sets (.srs)';

  @override
  String rule_sets_arg0_arg1_d10bae(String arg0, String arg1) {
    return 'Rule-sets ($arg0/$arg1)';
  }

  @override
  String rule_sets_updated_arg0_7923fb(String arg0) {
    return 'Rule-sets updated: $arg0';
  }

  @override
  String rule_sets_updated_arg0_ok_arg1_faile_85372b(String arg0, String arg1) {
    return 'Rule-sets updated: $arg0 ok, $arg1 failed';
  }

  @override
  String get rule_sets_are_already_updating_97c7ed =>
      'Rule-sets are already updating…';

  @override
  String get subscriptions_nodes_rules_snapshots_f9baa7 =>
      'Subscriptions, nodes, rules, snapshots and logs live on this device and are removed when you clear app data or uninstall. WebDAV passwords and Tailscale auth keys are stripped from backups.';

  @override
  String download_failed_arg0_e74afd(String arg0) {
    return 'Download failed: $arg0';
  }

  @override
  String get subscription_and_rule_set_downloads_af1394 =>
      'Subscription and rule-set downloads, your update feed, WebDAV sync, same-LAN transfer, exit IP lookup (ip-api.com), DNS tests, proxy nodes and the Tailscale control plane. Routa has no server backend of its own.';

  @override
  String import_failed_arg0_7ac73f(String arg0) {
    return 'Import failed: $arg0';
  }

  @override
  String get subscription_auto_update_7eb2f3 => 'Subscription auto-update';

  @override
  String get subscription_url_c4aac8 => 'Subscription URL';

  @override
  String get url_a78d26 => 'URL';

  @override
  String get use_f37df1 => 'Use';

  @override
  String get set_as_exit_035582 => 'Set as exit';

  @override
  String get settings_175f87 => 'Settings';

  @override
  String get diagnostics_core_6fcc6a => 'Diagnostics & core';

  @override
  String get diagnostic_tools_d6a652 => 'Diagnostic tools';

  @override
  String domain_already_exists_in_arg0_6f70eb(String arg0) {
    return 'Domain already exists in \"$arg0\"';
  }

  @override
  String get this_feed_provides_no_download_link_8c50ad =>
      'This feed provides no download link';

  @override
  String get no_rules_match_this_filter_f3d6a9 => 'No rules match this filter';

  @override
  String get this_connection_has_no_domain_or_ip_24f598 =>
      'This connection has no domain or IP';

  @override
  String get language_b91d33 => 'Language';

  @override
  String get import_and_enable_a_subscription_fir_06937e =>
      'Import and enable a subscription first';

  @override
  String get connect_first_to_test_latency_e6ba09 =>
      'Connect first to test latency';

  @override
  String get configure_a_webdav_url_first_f4a1ae =>
      'Configure a WebDAV URL first';

  @override
  String get allow_routa_to_install_unknown_apps_093a6a =>
      'Allow Routa to install unknown apps in system settings, then come back and tap Reinstall.';

  @override
  String get value_is_required_dbf8c3 => 'Value is required';

  @override
  String get please_enter_a_scene_name_7468b4 => 'Please enter a scene name';

  @override
  String get enter_a_valid_server_and_port_45b1d2 =>
      'Enter a valid server and port';

  @override
  String header_line_arg0_must_be_key_value_573757(String arg0) {
    return 'Header line $arg0 must be Key: Value';
  }

  @override
  String get headers_key_value_per_line_c1ee20 =>
      'Headers (Key: Value per line)';

  @override
  String get enter_a_dns_address_28a100 => 'Enter a DNS address';

  @override
  String get enter_the_share_link_d78bf0 => 'Enter the share link';

  @override
  String get enter_a_valid_ip_cidr_e_g_10_0_0_0_8_d42d2f =>
      'Enter a valid IP/CIDR, e.g. 10.0.0.0/8 or 1.1.1.1/32';

  @override
  String get enter_a_valid_domain_suffix_e_g_open_9e9152 =>
      'Enter a valid domain suffix, e.g. openai.com';

  @override
  String get enter_a_valid_domain_or_ip_2ad9db => 'Enter a valid domain or IP';

  @override
  String get enter_a_valid_domain_e_g_api_example_d6dadf =>
      'Enter a valid domain, e.g. api.example.com';

  @override
  String get enter_a_valid_package_name_e_g_com_e_bce0e7 =>
      'Enter a valid package name, e.g. com.example.app';

  @override
  String get enter_a_valid_http_s_srs_url_b1a57e =>
      'Enter a valid http(s) .srs URL';

  @override
  String get enter_a_valid_http_s_url_38cf78 => 'Enter a valid http(s) URL';

  @override
  String get enter_a_valid_http_s_rule_set_url_19d391 =>
      'Enter a valid http(s) rule-set URL';

  @override
  String get enter_a_valid_http_s_subscription_ur_c091d6 =>
      'Enter a valid http(s) subscription URL';

  @override
  String get to_333f36 => 'Timeout';

  @override
  String get timeout_6b9cb8 => 'Timeout';

  @override
  String get system_aa847a => 'System';

  @override
  String get match_your_wallpaper_and_system_colo_d31c18 =>
      'Match your wallpaper and system colors';

  @override
  String get follow_the_currently_selected_node_a_c26615 =>
      'Follow the currently selected node / auto';

  @override
  String get insecure_021c57 => 'Insecure';

  @override
  String get tap_the_button_to_connect_79cc05 => 'Tap the button to connect';

  @override
  String get inspect_domain_or_ip_0c18c2 => 'Inspect domain or IP';

  @override
  String get enter_a_custom_dns_server_96236a => 'Enter a custom DNS server';

  @override
  String get no_inline_domains_yet_add_a_domain_o_5f1278 =>
      'No inline domains yet. Add a domain or IP below.';

  @override
  String get process_e14613 => 'process';

  @override
  String get process_name_f51db5 => 'Process name';

  @override
  String get process_name_cannot_contain_spaces_d44ea4 =>
      'Process name cannot contain spaces';

  @override
  String get remote_dns_be9286 => 'Remote DNS';

  @override
  String remote_dns_arg0_arg1_ms_168532(String arg0, String arg1) {
    return 'Remote DNS: $arg0 $arg1 ms';
  }

  @override
  String get full_url_of_the_remote_backup_file_fe82d1 =>
      'Full URL of the remote backup file';

  @override
  String get remote_file_url_876581 => 'Remote file URL';

  @override
  String get remote_folder_is_missing_create_it_o_97e118 =>
      'Remote folder is missing; create it on the WebDAV server first';

  @override
  String get connect_5752f8 => 'Connect';

  @override
  String get connection_network_a55131 => 'Connection & network';

  @override
  String get connecting_56d14c => 'Connecting…';

  @override
  String get connect_to_test_latency_ddd8d4 => 'Connect to test latency';

  @override
  String get connect_first_to_switch_this_group_7ef4fb =>
      'Connect first to switch this group';

  @override
  String get connect_first_to_test_latency_2a9c04 =>
      'Connect first to test latency';

  @override
  String get connection_error_82d608 => 'Connection error';

  @override
  String get reach_tailnet_devices_accept_routes_d6abb6 =>
      'Reach tailnet devices, accept routes, use an exit node';

  @override
  String get error_f24e19 => 'Error';

  @override
  String get while_connected_exit_the_ui_process_89f7ce =>
      'While connected, exit the UI process about 2 seconds after backgrounding and keep only the VPN core; reopening cold-starts the app';

  @override
  String get connection_timed_out_d39519 => 'Connection timed out';

  @override
  String get quit_routa_ea36e2 => 'Quit Routa';

  @override
  String get choose_one_for_latency_tests_b35245 =>
      'Choose one for latency tests';

  @override
  String get choose_a_mode_above_to_pick_apps_you_1fece2 =>
      'Choose a mode above to pick apps. Your selection is kept when toggling off.';

  @override
  String get destination_cabf82 => 'Destination';

  @override
  String get select_backup_7c4f23 => 'Select backup';

  @override
  String get choose_node_group_043119 => 'Choose node / group…';

  @override
  String get select_file_6c9680 => 'Select file';

  @override
  String get notifications_shortcuts_579b76 => 'Notifications & shortcuts';

  @override
  String get live_speed_in_notification_4f4bb3 => 'Live speed in notification';

  @override
  String get show_node_name_in_notification_ae13dd =>
      'Show node name in notification';

  @override
  String get your_data_stays_on_your_device_843ee3 =>
      'Your data stays on your device';

  @override
  String get config_validation_eaa176 => 'Config validation';

  @override
  String get config_preview_1fc4dc => 'Config preview';

  @override
  String get reinstall_262dda => 'Reinstall';

  @override
  String get run_again_9a8478 => 'Run again';

  @override
  String get re_detect_core_db1c31 => 'Re-detect core';

  @override
  String get retry_303964 => 'Retry';

  @override
  String get retry_download_1a69da => 'Retry download';

  @override
  String get invalid_link_279ee2 => 'Invalid link';

  @override
  String get no_expiry_b8cc0a => 'No expiry';

  @override
  String get flashlight_639cac => 'Flashlight';

  @override
  String get extra_optional_ecd6bf => 'Extra (optional)';

  @override
  String get privacy_8b8a68 => 'Privacy';

  @override
  String get privacy_policy_09b498 => 'Privacy policy';

  @override
  String get hide_ip_c3aeae => 'Hide IP';

  @override
  String get administrator_required_a9aea5 => 'Administrator required';

  @override
  String get requires_admin_prompts_to_restart_62d618 =>
      'Requires admin; prompts to restart';

  @override
  String get preview_the_generated_sing_box_json_a0fb8e =>
      'Preview the generated sing-box JSON';

  @override
  String get show_activity_logs_on_home_a8103a =>
      'Show Activity & logs on Home';

  @override
  String get advanced_5fce65 => 'Advanced';

  @override
  String get advanced_connection_1bc5cc => 'Advanced connection';

  @override
  String get default_proxy_936134 => 'Default proxy';

  @override
  String get official_control_plane_default_adf6ed =>
      'Official control plane (default)';

  @override
  String get default_894fc0 => 'Default';

  @override
  String get system_hostname_962464 => 'System hostname';

  @override
  String get default_order_6bb479 => 'Default order';

  @override
  String arg0_skipped_3e89df(String arg0) {
    return ' ($arg0 skipped)';
  }

  @override
  String get region_hk => 'Hong Kong';

  @override
  String get region_jp => 'Japan';

  @override
  String get region_us => 'United States';

  @override
  String get region_sg => 'Singapore';

  @override
  String get region_tw => 'Taiwan';

  @override
  String get region_kr => 'South Korea';

  @override
  String get region_gb => 'United Kingdom';

  @override
  String get region_de => 'Germany';

  @override
  String get region_fr => 'France';

  @override
  String get region_ca => 'Canada';

  @override
  String get region_au => 'Australia';

  @override
  String get region_nl => 'Netherlands';

  @override
  String get region_ru => 'Russia';

  @override
  String get region_tr => 'Turkey';

  @override
  String get region_in => 'India';

  @override
  String get region_other => 'Other';

  @override
  String get dns_cloudflare_label => 'Cloudflare (1.1.1.1)';

  @override
  String get dns_google_label => 'Google (8.8.8.8)';

  @override
  String get dns_quad9_label => 'Quad9 (9.9.9.9)';

  @override
  String get dns_custom_label => 'Custom DNS…';

  @override
  String get dns_ali_label => 'AliDNS (223.5.5.5)';

  @override
  String get dns_dnspod_label => 'DNSPod (119.29.29.29)';

  @override
  String get dns_system_label => 'System DNS';

  @override
  String get accent_obsidian => 'Obsidian';

  @override
  String get accent_emerald => 'Emerald';

  @override
  String get accent_cobalt => 'Google Blue';

  @override
  String get accent_amber => 'Amber';

  @override
  String get scene_ai_title => 'AI Services';

  @override
  String get scene_ai_desc => 'OpenAI · Claude · Gemini · Cursor';

  @override
  String get scene_dev_title => 'Developer Services';

  @override
  String get scene_dev_desc => 'GitHub · Docker · npm · PyPI';

  @override
  String get scene_streaming_title => 'Streaming';

  @override
  String get scene_streaming_desc => 'YouTube · Netflix · Disney+ · Spotify';

  @override
  String get scene_cn_lan_title => 'China & LAN';

  @override
  String get scene_cn_lan_desc =>
      'Direct for China sites, private ranges and localhost';

  @override
  String get scene_ads_title => 'Ads & Tracking';

  @override
  String get scene_ads_desc =>
      'Reject common ad, analytics and tracking domains';

  @override
  String get ruleset_ai_global => 'AI services (global)';

  @override
  String get ruleset_dev => 'Developer services';

  @override
  String get ruleset_cn_domain => 'China domains';

  @override
  String get ruleset_cn_ip => 'China IPs';

  @override
  String get ruleset_ads => 'Ads & tracking';

  @override
  String get match_domain_suffix => 'Domain suffix';

  @override
  String get match_domain => 'Exact domain';

  @override
  String get match_domain_keyword => 'Domain keyword';

  @override
  String get match_domain_regex => 'Domain regex';

  @override
  String get match_ip_cidr => 'IP / CIDR';

  @override
  String get match_port => 'Destination port';

  @override
  String get match_process_name => 'Process name';

  @override
  String get match_package_name => 'Package name';

  @override
  String get built_in_apps_title => 'Common apps & Google services';

  @override
  String get network_core_status => 'Core status';

  @override
  String get network_dns_lookup => 'DNS lookup';

  @override
  String get network_connectivity => 'Connectivity';

  @override
  String get network_exit_ip => 'Exit IP';

  @override
  String get network_active_latency => 'Active node latency';

  @override
  String get nav_connect => 'Connect';

  @override
  String get nav_proxies => 'Proxies';

  @override
  String get nav_settings => 'Settings';

  @override
  String get group_kind_auto => 'Auto select';

  @override
  String get group_kind_failover => 'Failover';

  @override
  String get group_kind_manual => 'Manual';

  @override
  String group_summary_nodes_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  ) {
    return '$arg0 · $arg1 nodes$arg2';
  }

  @override
  String group_target_subtitle_arg0_arg1(String arg0, String arg1) {
    return '$arg0 · $arg1 nodes';
  }

  @override
  String group_nodes_count_kind_arg0_arg1(String arg0, String arg1) {
    return '$arg0 nodes · $arg1';
  }

  @override
  String group_current_suffix_arg0(String arg0) {
    return ' · $arg0';
  }

  @override
  String get update_failed_suffix => ' · last failed';

  @override
  String subscription_status_line_arg0_arg1_arg2_arg3(
    String arg0,
    String arg1,
    String arg2,
    String arg3,
  ) {
    return '$arg0 nodes$arg1 · $arg2$arg3';
  }

  @override
  String restore_webdav_confirm_arg0(String arg0) {
    return '$arg0\nCurrent configuration will be replaced (a local snapshot is created first; secrets are excluded).';
  }

  @override
  String restore_lan_confirm_arg0(String arg0) {
    return '$arg0\nCurrent configuration will be replaced (a local snapshot is created first).';
  }

  @override
  String subscription_parse_failed_arg0(String arg0) {
    return 'Failed to parse subscription$arg0';
  }

  @override
  String no_supported_nodes_arg0(String arg0) {
    return 'No supported nodes found$arg0';
  }

  @override
  String get native_state_connecting => 'Connecting';

  @override
  String get native_state_connected => 'Connected';

  @override
  String get native_state_disconnecting => 'Disconnecting';

  @override
  String get native_mode_global => 'Global';

  @override
  String get native_mode_direct => 'Direct';

  @override
  String get native_mode_auto => 'Auto';

  @override
  String get native_action_disconnect => 'Disconnect';

  @override
  String get native_action_cycle_mode => 'Switch mode';

  @override
  String get native_channel_name => 'Routa VPN status';

  @override
  String get native_channel_description =>
      'VPN connection status and live speed';

  @override
  String get native_tile_connecting => 'Connecting…';

  @override
  String get native_tile_disconnecting => 'Stopping…';

  @override
  String get native_tile_off => 'Off';

  @override
  String get native_config_check_timeout => 'Configuration check timed out';

  @override
  String get native_activity_destroyed => 'Activity destroyed';

  @override
  String backup_exported_time_arg0(String arg0) {
    return 'Exported: $arg0';
  }

  @override
  String backup_summary_counts_arg0_arg1_arg2(
    String arg0,
    String arg1,
    String arg2,
  ) {
    return '$arg0 subscriptions · $arg1 nodes · $arg2 custom rules';
  }

  @override
  String get same_signature_update_hint =>
      'Android in-place updates require the same signing key';

  @override
  String get notifications_disabled_title => 'Notifications disabled';

  @override
  String get notifications_disabled_subtitle =>
      'Tap to open system settings to show live speed and actions';

  @override
  String get system_notification_settings => 'System notification settings';

  @override
  String get power_saver_subtitle_desktop =>
      'Pause live telemetry and logs outside Connect/Activity and in background';

  @override
  String get confirm_close_all_connections => 'Close all active connections?';

  @override
  String get confirm_clear_history => 'Clear all connection history?';

  @override
  String get confirm_clear_logs => 'Clear all logs?';

  @override
  String get confirm_delete_custom_rule => 'Delete this custom rule?';

  @override
  String get core_redetected => 'Core re-detected';

  @override
  String get export_diagnostic_logs_title => 'Export diagnostic logs';

  @override
  String get native_vpn_service_crashed =>
      'VPN service stopped after an unexpected crash';

  @override
  String get native_vpn_repeated_restart =>
      'VPN service stopped after repeated unexpected restarts';
}
