import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/proxy_node.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

/// Adds a new manual node or edits an existing node's parameters / raw outbound JSON.
Future<void> showNodeEditorSheet(BuildContext context, WidgetRef ref, {ProxyNode? node}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 620),
    builder: (_) => _NodeEditorSheet(node: node),
  );
}

const _nodeTypes = <String>[
  'vless',
  'vmess',
  'trojan',
  'shadowsocks',
  'hysteria2',
  'tuic',
  'anytls',
  'wireguard',
  'http',
  'socks',
  'mieru',
  'juicity',
  'trusttunnel',
];

class _NodeEditorSheet extends ConsumerStatefulWidget {
  const _NodeEditorSheet({this.node});
  final ProxyNode? node;

  @override
  ConsumerState<_NodeEditorSheet> createState() => _NodeEditorSheetState();
}

class _NodeEditorSheetState extends ConsumerState<_NodeEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _serverCtrl;
  late final TextEditingController _portCtrl;
  late final TextEditingController _credCtrl;
  late final TextEditingController _extraCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _sniCtrl;
  late final TextEditingController _pathCtrl;
  late final TextEditingController _hostCtrl;
  late final TextEditingController _jsonCtrl;

  String _type = 'vless';
  String _transport = 'tcp';
  bool _tls = false;
  bool _insecure = false;
  bool _jsonMode = false;
  String? _error;
  Map<String, dynamic>? _originalOutbound;
  String? _originalType;

  bool get _editing => widget.node != null;

  static Map<String, dynamic> _deepCopyMap(Map<dynamic, dynamic> source) {
    final out = <String, dynamic>{};
    source.forEach((key, value) {
      out[key.toString()] = _deepCopyValue(value);
    });
    return out;
  }

  static Object? _deepCopyValue(Object? value) {
    if (value is Map) return _deepCopyMap(value);
    if (value is List) return value.map(_deepCopyValue).toList();
    return value;
  }

  @override
  void initState() {
    super.initState();
    final n = widget.node;
    final out = n?.outbound ?? const <String, dynamic>{};
    _originalType = n?.type;
    _originalOutbound = n == null ? null : _deepCopyMap(out);
    _nameCtrl = TextEditingController(text: n?.name ?? '');
    _serverCtrl = TextEditingController(text: n?.server ?? '');
    _portCtrl = TextEditingController(text: n != null && n.port > 0 ? '${n.port}' : '443');
    _credCtrl = TextEditingController();
    _extraCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    _sniCtrl = TextEditingController();
    _pathCtrl = TextEditingController();
    _hostCtrl = TextEditingController();
    _jsonCtrl = TextEditingController(text: n == null ? '' : _pretty(out));
    if (n != null) _loadFromOutbound(out);
  }

  void _loadFromOutbound(Map<String, dynamic> out) {
    _type = _nodeTypes.contains(out['type']) ? out['type'].toString() : 'vless';
    final tls = out['tls'];
    if (tls is Map) {
      _tls = tls['enabled'] == true;
      _insecure = tls['insecure'] == true;
      _sniCtrl.text = (tls['server_name'] ?? '').toString();
    }
    final transport = out['transport'];
    if (transport is Map) {
      final t = (transport['type'] ?? 'tcp').toString();
      _transport = const {'ws', 'grpc', 'xhttp', 'httpupgrade', 'http'}.contains(t) ? t : 'tcp';
      _pathCtrl.text = (transport['path'] ?? transport['service_name'] ?? '').toString();
      final hostValue = transport['host'];
      if (hostValue is List) {
        _hostCtrl.text = hostValue.map((e) => e.toString()).join(',');
      } else if (hostValue != null) {
        _hostCtrl.text = hostValue.toString();
      } else if (transport['headers'] is Map) {
        final headers = transport['headers'] as Map;
        _hostCtrl.text = (headers['Host'] ?? headers['host'] ?? '').toString();
      }
    }
    switch (_type) {
      case 'vless':
      case 'vmess':
        _credCtrl.text = (out['uuid'] ?? '').toString();
      case 'tuic':
      case 'juicity':
        _credCtrl.text = (out['uuid'] ?? '').toString();
        _extraCtrl.text = (out['password'] ?? '').toString();
      case 'shadowsocks':
        _credCtrl.text = (out['password'] ?? '').toString();
        _extraCtrl.text = (out['method'] ?? 'aes-128-gcm').toString();
      case 'wireguard':
        _credCtrl.text = (out['private_key'] ?? '').toString();
        _extraCtrl.text = (out['peer_public_key'] ?? '').toString();
        final addr = out['local_address'];
        if (addr is List) _addressCtrl.text = addr.join(',');
      case 'http':
      case 'socks':
      case 'mieru':
      case 'trusttunnel':
        _credCtrl.text = (out['username'] ?? '').toString();
        _extraCtrl.text = (out['password'] ?? '').toString();
      default:
        _credCtrl.text = (out['password'] ?? '').toString();
    }
    if (_type == 'trojan' || _type == 'hysteria2' || _type == 'anytls' || _type == 'tuic' || _type == 'juicity' || _type == 'trusttunnel') {
      _tls = true;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _serverCtrl.dispose();
    _portCtrl.dispose();
    _credCtrl.dispose();
    _extraCtrl.dispose();
    _addressCtrl.dispose();
    _sniCtrl.dispose();
    _pathCtrl.dispose();
    _hostCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  String get _credLabel {
    final isZh = context.isZh;
    switch (_type) {
      case 'vless':
      case 'vmess':
      case 'tuic':
      case 'juicity':
        return 'UUID';
      case 'wireguard':
        return isZh ? '私钥 (Private Key)' : 'Private key';
      case 'http':
      case 'socks':
      case 'mieru':
      case 'trusttunnel':
        return isZh ? '用户名' : 'Username';
      default:
        return isZh ? '密码' : 'Password';
    }
  }

  String get _extraLabel {
    final isZh = context.isZh;
    switch (_type) {
      case 'wireguard':
        return isZh ? '公钥 (Public Key)' : 'Public key';
      case 'shadowsocks':
        return isZh ? '加密方式' : 'Method';
      case 'tuic':
      case 'juicity':
      case 'http':
      case 'socks':
      case 'mieru':
      case 'trusttunnel':
        return isZh ? '密码' : 'Password';
      default:
        return isZh ? '附加参数（可选）' : 'Extra (optional)';
    }
  }

  bool get _needsExtra => const {'wireguard', 'shadowsocks', 'tuic', 'juicity', 'http', 'socks', 'mieru', 'trusttunnel'}.contains(_type);
  bool get _supportsTransport => const {'vless', 'vmess', 'trojan'}.contains(_type);
  bool get _tlsMandatory => const {'hysteria2', 'tuic', 'anytls', 'juicity', 'trusttunnel'}.contains(_type);

  Map<String, dynamic> _buildOutboundFromForm() {
    final name = _nameCtrl.text.trim();
    final server = _serverCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? 0;
    if (server.isEmpty || port <= 0 || port > 65535) {
      throw const FormatException('missing server/port');
    }
    final cred = _credCtrl.text.trim();
    final extra = _extraCtrl.text.trim();
    final sameType = _originalType == _type && _originalOutbound != null;
    // Start from the original outbound so advanced parameters not exposed by
    // the compact form (REALITY keys, uTLS fingerprint, flow, plugin options,
    // extra handshake/AWG fields, ...) survive edits.
    final out = sameType ? _deepCopyMap(_originalOutbound!) : <String, dynamic>{};
    out['type'] = _type;
    out['tag'] = name.isEmpty ? '$server:$port' : name;
    out['server'] = server;
    out['server_port'] = port;
    switch (_type) {
      case 'vless':
        out['uuid'] = cred;
        out['packet_encoding'] = out['packet_encoding'] ?? 'xudp';
      case 'vmess':
        out['uuid'] = cred;
        out['security'] = out['security'] ?? 'auto';
        out['alter_id'] = out['alter_id'] ?? 0;
        out['packet_encoding'] = out['packet_encoding'] ?? 'xudp';
      case 'trojan':
        out['password'] = cred;
      case 'shadowsocks':
        out['method'] = extra.isEmpty ? 'aes-128-gcm' : extra;
        out['password'] = cred;
      case 'hysteria2':
      case 'anytls':
        out['password'] = cred;
      case 'tuic':
      case 'juicity':
        out['uuid'] = cred;
        out['password'] = extra;
        if (_type == 'tuic') out['congestion_control'] = out['congestion_control'] ?? 'bbr';
      case 'wireguard':
        out['private_key'] = cred;
        out['peer_public_key'] = extra;
        final addresses = _addressCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .map((a) => a.contains('/') ? a : (a.contains(':') ? '$a/128' : '$a/32'))
            .toList();
        out['local_address'] = addresses.isEmpty ? ['172.16.0.2/32'] : addresses;
      case 'http':
      case 'socks':
        if (cred.isNotEmpty) {
          out['username'] = cred;
        } else {
          out.remove('username');
        }
        if (extra.isNotEmpty) {
          out['password'] = extra;
        } else {
          out.remove('password');
        }
        if (_type == 'socks') out['version'] = out['version'] ?? '5';
      case 'mieru':
        out['username'] = cred;
        out['password'] = extra;
        final existingBindings = out['portBindings'];
        if (existingBindings is! List || existingBindings.isEmpty) {
          out['portBindings'] = [
            {'protocol': 'TCP', 'port': port},
          ];
        } else if (port != widget.node?.port && existingBindings.length == 1 && existingBindings.first is Map) {
          final binding = _deepCopyMap(existingBindings.first as Map);
          binding['port'] = port;
          out['portBindings'] = [binding];
        }
      case 'trusttunnel':
        out['username'] = cred;
        out['password'] = extra;
        out['quic'] = out['quic'] ?? false;
    }

    if (_supportsTransport) {
      if (_transport == 'tcp') {
        out.remove('transport');
      } else {
        final originalTransport = sameType && _originalOutbound?['transport'] is Map
            ? _deepCopyMap(_originalOutbound!['transport'] as Map)
            : null;
        final map = originalTransport != null && originalTransport['type'] == _transport
            ? originalTransport
            : <String, dynamic>{};
        final path = _pathCtrl.text.trim();
        final host = _hostCtrl.text.trim();
        map['type'] = _transport;
        switch (_transport) {
          case 'ws':
            map['path'] = path.isEmpty ? '/' : path;
            final headers = <String, String>{};
            if (map['headers'] is Map) {
              (map['headers'] as Map).forEach((k, v) {
                if (k.toString().toLowerCase() != 'host') headers[k.toString()] = v.toString();
              });
            }
            if (host.isNotEmpty) headers['Host'] = host;
            if (headers.isEmpty) {
              map.remove('headers');
            } else {
              map['headers'] = headers;
            }
          case 'grpc':
            map['service_name'] = path;
          case 'xhttp':
            map['path'] = path.isEmpty ? '/' : path;
            if (host.isNotEmpty) {
              map['host'] = host;
            } else {
              map.remove('host');
            }
            map['mode'] = map['mode'] ?? 'auto';
          case 'httpupgrade':
            map['path'] = path.isEmpty ? '/' : path;
            if (host.isNotEmpty) {
              map['host'] = host;
            } else {
              map.remove('host');
            }
          case 'http':
            map['path'] = path.isEmpty ? '/' : path;
            if (host.isNotEmpty) {
              map['host'] = host.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
            } else {
              map.remove('host');
            }
        }
        out['transport'] = map;
      }
    }

    if (_tls || _tlsMandatory) {
      final originalTls = sameType && _originalOutbound?['tls'] is Map
          ? _deepCopyMap(_originalOutbound!['tls'] as Map)
          : <String, dynamic>{};
      final sni = _sniCtrl.text.trim();
      final tls = <String, dynamic>{
        ...originalTls,
        'enabled': true,
        'server_name': sni.isEmpty ? server : sni,
      };
      if (_insecure) {
        tls['insecure'] = true;
      } else {
        tls.remove('insecure');
      }
      out['tls'] = tls;
    } else {
      out.remove('tls');
    }
    return out;
  }

  void _syncJsonFromForm() {
    try {
      _jsonCtrl.text = _pretty(_buildOutboundFromForm());
    } catch (_) {
      // Keep existing JSON if the form is still incomplete.
    }
  }

  void _syncFormFromJson() {
    try {
      final decoded = jsonDecode(_jsonCtrl.text);
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        final type = map['type'].toString();
        _type = _nodeTypes.contains(type) ? type : _type;
        _originalType = _type;
        _originalOutbound = _deepCopyMap(map);
        if (map['server'] != null) _serverCtrl.text = map['server'].toString();
        if (map['server_port'] != null) _portCtrl.text = map['server_port'].toString();
        if ((map['tag'] ?? '').toString().isNotEmpty && _nameCtrl.text.trim().isEmpty) {
          _nameCtrl.text = map['tag'].toString();
        }
        _loadFromOutbound(map);
      }
    } catch (_) {}
  }

  void _toggleJsonMode() {
    setState(() {
      _error = null;
      if (_jsonMode) {
        _syncFormFromJson();
      } else {
        _syncJsonFromForm();
      }
      _jsonMode = !_jsonMode;
    });
  }

  void _save() {
    final isZh = context.isZh;
    Map<String, dynamic> outbound;
    if (_jsonMode) {
      try {
        final decoded = jsonDecode(_jsonCtrl.text);
        if (decoded is! Map) throw const FormatException('not an object');
        outbound = _deepCopyMap(decoded);
        final type = (outbound['type'] ?? '').toString().trim().toLowerCase();
        if (!_nodeTypes.contains(type)) {
          throw FormatException(isZh ? '不支持的协议类型' : 'unsupported type');
        }
        outbound['type'] = type;
        final server = (outbound['server'] ?? '').toString().trim();
        if (server.isEmpty) {
          throw FormatException(isZh ? '缺少 server' : 'missing server');
        }
        outbound['server'] = server;
        final rawPort = outbound['server_port'];
        final port = rawPort is num ? rawPort.toInt() : int.tryParse(rawPort?.toString() ?? '');
        if (port == null || port <= 0 || port > 65535) {
          throw FormatException(isZh ? 'server_port 无效' : 'invalid server_port');
        }
        outbound['server_port'] = port;
        final name = _nameCtrl.text.trim();
        if (name.isNotEmpty) outbound['tag'] = name;
      } catch (e) {
        setState(() => _error = isZh ? 'JSON 无效：$e' : 'Invalid JSON: $e');
        return;
      }
    } else {
      try {
        outbound = _buildOutboundFromForm();
      } catch (_) {
        setState(() => _error = isZh ? '请填写有效的服务器与端口' : 'Enter a valid server and port');
        return;
      }
    }
    // Never keep a stale share link after parameters changed; QR/copy will
    // regenerate from the current outbound JSON instead.
    final base = ProxyNode.fromOutbound(outbound, rawLink: null);
    final name = _nameCtrl.text.trim();
    final named = name.isNotEmpty && name != base.name ? base.withName(name) : base;
    final node = ProxyNode(
      id: widget.node?.id ?? named.id,
      name: named.name,
      type: named.type,
      server: named.server,
      port: named.port,
      outbound: named.outbound,
      rawLink: null,
    );
    final controller = ref.read(appControllerProvider.notifier);
    if (_editing) {
      controller.updateNode(widget.node!.tag, node);
    } else {
      controller.addManualNode(node);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _editing ? (isZh ? '编辑节点' : 'Edit node') : (isZh ? '手动添加节点' : 'Add node manually'),
                    style: context.texts.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: _toggleJsonMode,
                  child: Text(
                    _jsonMode ? (isZh ? '表单模式' : 'Form') : 'JSON',
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.accent),
                  ),
                ),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: p.muted)),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: isZh ? '节点名称' : 'Node name', hintText: isZh ? '例如 日本 IPLC 01' : 'e.g. Japan IPLC 01'),
            ),
            if (_jsonMode) ...[
              const SizedBox(height: 10),
              Text(
                isZh ? '原始 sing-box Outbound JSON（可粘贴完整配置或编辑字段）' : 'Raw sing-box outbound JSON',
                style: TextStyle(fontSize: 11.5, color: p.muted),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _jsonCtrl,
                maxLines: 12,
                minLines: 8,
                style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12, height: 1.4),
                decoration: const InputDecoration(hintText: '{"type":"vless","server":"...","server_port":443,...}'),
              ),
            ] else ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<String>(
                      initialValue: _type,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: isZh ? '协议类型' : 'Type'),
                      items: [
                        for (final t in _nodeTypes)
                          DropdownMenuItem(value: t, child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 12.5))),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _type = v;
                          if (_tlsMandatory) _tls = true;
                          if (v == 'wireguard' && _portCtrl.text.trim() == '443') _portCtrl.text = '51820';
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: _serverCtrl,
                      style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5),
                      decoration: InputDecoration(labelText: isZh ? '服务器' : 'Server', hintText: 'example.com'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: _portCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Port'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _credCtrl,
                style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5),
                decoration: InputDecoration(labelText: _credLabel),
              ),
              if (_needsExtra) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _extraCtrl,
                  style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5),
                  decoration: InputDecoration(labelText: _extraLabel),
                ),
              ],
              if (_type == 'wireguard') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _addressCtrl,
                  style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5),
                  decoration: InputDecoration(
                    labelText: isZh ? '本地地址 (Address)' : 'Local address',
                    hintText: '172.16.0.2/32',
                  ),
                ),
              ],
              if (_supportsTransport || !_tlsMandatory) ...[
                const SizedBox(height: 10),
                if (_supportsTransport)
                  Row(
                    children: [
                      SizedBox(
                        width: 118,
                        child: DropdownButtonFormField<String>(
                          initialValue: _transport,
                          isExpanded: true,
                          decoration: InputDecoration(labelText: isZh ? '传输' : 'Transport'),
                          items: [
                            for (final t in const ['tcp', 'ws', 'grpc', 'xhttp', 'httpupgrade', 'http'])
                              DropdownMenuItem(
                                value: t,
                                child: Text(t == 'http' ? 'H2' : t.toUpperCase(), style: const TextStyle(fontSize: 12)),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _transport = v);
                          },
                        ),
                      ),
                      if (_transport != 'tcp') ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _pathCtrl,
                            style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
                            decoration: InputDecoration(labelText: _transport == 'grpc' ? 'Service Name' : 'Path', hintText: '/'),
                          ),
                        ),
                      ],
                    ],
                  ),
                if (_supportsTransport && _transport != 'tcp' && _transport != 'grpc') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _hostCtrl,
                    style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
                    decoration: const InputDecoration(labelText: 'Host', hintText: 'cdn.example.com'),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text('TLS', style: TextStyle(fontSize: 13, color: p.text)),
                        value: _tls || _tlsMandatory,
                        onChanged: _tlsMandatory ? null : (v) => setState(() => _tls = v),
                      ),
                    ),
                    if (_tls || _tlsMandatory) ...[
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _sniCtrl,
                          style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
                          decoration: const InputDecoration(labelText: 'SNI', hintText: 'example.com'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 76,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(isZh ? '跳过校验' : 'Insecure', style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                          value: _insecure,
                          onChanged: (v) => setState(() => _insecure = v),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: isZh ? '取消' : 'Cancel',
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: _editing ? (isZh ? '保存修改' : 'Save') : (isZh ? '添加节点' : 'Add node'),
                  icon: Icons.check_rounded,
                  onPressed: _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _pretty(Map<String, dynamic> map) {
    try {
      return const JsonEncoder.withIndent('  ').convert(map);
    } catch (_) {
      return map.toString();
    }
  }
}
