import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = [
      (
        Icons.shield_outlined,
        context.l10n.no_account_no_telemetry_no_ads_b23199,
        context.l10n.routa_collects_no_usage_analytics_de_abe32f,
      ),
      (
        Icons.storage_outlined,
        context.l10n.your_data_stays_on_your_device_843ee3,
        context.l10n.subscriptions_nodes_rules_snapshots_f9baa7,
      ),
      (
        Icons.cloud_done_outlined,
        context.l10n.only_connects_when_you_ask_d1ba60,
        context.l10n.subscription_and_rule_set_downloads_af1394,
      ),
      (
        Icons.perm_data_setting_outlined,
        context.l10n.permissions_serve_specific_features_a26a69,
        context.l10n.vpn_for_tunneling_notifications_for_76b677,
      ),
      (
        Icons.description_outlined,
        context.l10n.full_policy_ceabbc,
        context.l10n.the_complete_policy_lives_in_privacy_087693,
      ),
    ];
    return RoutaSubpageScaffold(
      title: context.l10n.privacy_8b8a68,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          RoutaCard(
            padding: const EdgeInsets.all(20),
            color: Color.alphaBlend(
              p.accent.withValues(alpha: p.isDark ? 0.16 : 0.07),
              p.surface,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_outline_rounded, color: p.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    context.l10n.local_first_no_usage_data_is_sent_by_335130,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SettingsGroup(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(item.$1, size: 19, color: p.textSecondary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.$3,
                              style: TextStyle(
                                fontSize: 13,
                                color: p.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
