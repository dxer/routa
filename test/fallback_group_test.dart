import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/routing.dart';

ProxyNode _node(String tag) => ProxyNode(
      id: tag,
      name: tag,
      type: 'vless',
      server: '$tag.example.com',
      port: 443,
      outbound: {'type': 'vless', 'tag': tag, 'server': '$tag.example.com', 'server_port': 443},
    );

void main() {
  test('fallback node group compiles to a sing-box fallback outbound', () {
    final group = CustomNodeGroup(
      id: 'auto',
      name: 'Failover',
      kind: NodeGroupKind.fallback,
      nodeTags: const ['A', 'B'],
    );
    final restored = CustomNodeGroup.fromJson(group.toJson());
    expect(restored.kind, NodeGroupKind.fallback);

    final result = SingboxConfigCompiler.compile(
      settings: const AppSettings(delayTestUrl: 'https://example.com/204'),
      nodes: [_node('A'), _node('B')],
      scenes: const [],
      customRules: const [],
      customGroups: [group],
      finalTarget: RouteTarget.group('auto'),
      forceTun: true,
    );
    final outbounds = (result.config['outbounds'] as List).cast<Map<String, dynamic>>();
    final fb = outbounds.firstWhere((o) => o['tag'] == 'group-auto');
    expect(fb['type'], 'fallback');
    expect(fb['outbounds'], ['A', 'B']);
    expect(fb['url'], 'https://example.com/204');
    expect(fb['interval'], '10m');
    expect(result.config['route']['final'], 'group-auto');
  });
}
