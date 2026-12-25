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
  return showEditorPage<void>(
    context,
    (_) => _NodeEditorSheet(node: node),
    maxWidth: 680,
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
    // Reset all fields first so keys removed in JSON mode do not linger.
    _tls = false;
    _insecure = false;
    _sniCtrl.clear();
    _transport = 'tcp';
    _pathCtrl.clear();
    _hostCtrl.clear();
    _credCtrl.clear();
    _extraCtrl.clear();
    _addressCtrl.clear();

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
    switch (_type) {
      case 'vless':
      case 'vmess':
      case 'tuic':
      case 'juicity':
        return 'UUID';
      case 'wireguard':
        return context.l10n.private_key_685729;
      case 'http':
      case 'socks':
      case 'mieru':
      case 'trusttunnel':
        return context.l10n.username_5cc1ad;
      default:
        return context.l10n.password_35f7ff;
    }
  }

  String get _extraLabel {
    switch (_type) {
      case 'wireguard':
        return context.l10n.public_key_53e474;
      case 'shadowsocks':
        return context.l10n.method_de1f05;
      case 'tuic':
      case 'juicity':
      case 'http':
      case 'socks':
      case 'mieru':
      case 'trusttunnel':
        return context.l10n.password_35f7ff;
      default:
        return context.l10n.extra_optional_ecd6bf;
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

  bool _syncFormFromJson() {
    try {
      final decoded = jsonDecode(_jsonCtrl.text);
      if (decoded is! Map) {
        _error = context.l10n.invalid_json_arg0_2d098b(l10nArg('not an object'));
        return false;
      }
      final map = Map<String, dynamic>.from(decoded);
      final rawType = map['type']?.toString().trim().toLowerCase() ?? '';
      if (rawType.isNotEmpty && !_nodeTypes.contains(rawType)) {
        _error = context.l10n.unsupported_type_7fa2f2;
        return false;
      }
      _type = rawType.isNotEmpty ? rawType : _type;
      _originalType = _type;
      _originalOutbound = _deepCopyMap(map);
      _serverCtrl.text = (map['server'] ?? '').toString();
      _portCtrl.text = map['server_port']?.toString() ?? '443';
      if ((map['tag'] ?? '').toString().isNotEmpty && _nameCtrl.text.trim().isEmpty) {
        _nameCtrl.text = map['tag'].toString();
      }
      _loadFromOutbound(map);
      return true;
    } catch (e) {
      _error = context.l10n.invalid_json_arg0_2d098b(l10nArg(e));
      return false;
    }
  }

  void _toggleJsonMode() {
    setState(() {
      _error = null;
      if (_jsonMode) {
        if (!_syncFormFromJson()) return;
      } else {
        _syncJsonFromForm();
      }
      _jsonMode = !_jsonMode;
    });
  }

  void _save() {
    Map<String, dynamic> outbound;
    if (_jsonMode) {
      try {
        final decoded = jsonDecode(_jsonCtrl.text);
        if (decoded is! Map) throw const FormatException('not an object');
        outbound = _deepCopyMap(decoded);
        final type = (outbound['type'] ?? '').toString().trim().toLowerCase();
        if (!_nodeTypes.contains(type)) {
          throw FormatException(context.l10n.unsupported_type_7fa2f2);
        }
        outbound['type'] = type;
        final server = (outbound['server'] ?? '').toString().trim();
        if (server.isEmpty) {
          throw FormatException(context.l10n.missing_server_acbe43);
        }
        outbound['server'] = server;
        final rawPort = outbound['server_port'];
        final port = rawPort is num ? rawPort.toInt() : int.tryParse(rawPort?.toString() ?? '');
        if (port == null || port <= 0 || port > 65535) {
          throw FormatException(context.l10n.invalid_server_port_5d2a73);
        }
        outbound['server_port'] = port;
        final name = _nameCtrl.text.trim();
        if (name.isNotEmpty) outbound['tag'] = name;
      } catch (e) {
        setState(() => _error = context.l10n.invalid_json_arg0_2d098b(l10nArg(e)));
        return;
      }
    } else {
      try {
        outbound = _buildOutboundFromForm();
      } catch (_) {
        setState(() => _error = context.l10n.enter_a_valid_server_and_port_45b1d2);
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

  Widget _buildEndpointFields(BuildContext context, TextStyle monoStyle) {
    final typeField = DropdownButtonFormField<String>(
      initialValue: _type,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.l10n.type_31e4b0),
      items: [
        for (final t in _nodeTypes)
          DropdownMenuItem(
            value: t,
            child: Text(
              t.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
      ],
      onChanged: (v) {
        if (v == null) return;
        setState(() {
          _type = v;
          if (_tlsMandatory) _tls = true;
          if (v == 'wireguard' && _portCtrl.text.trim() == '443') {
            _portCtrl.text = '51820';
          }
        });
      },
    );
    final portField = TextField(
      controller: _portCtrl,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      style: monoStyle,
      decoration: InputDecoration(labelText: context.l10n.port_9c2863),
    );
    final serverField = TextField(
      controller: _serverCtrl,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enableSuggestions: false,
      style: monoStyle,
      decoration: InputDecoration(
        labelText: context.l10n.server_08d0e9,
        hintText: 'example.com',
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 460) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: typeField),
              const SizedBox(width: 12),
              SizedBox(width: 112, child: portField),
              const SizedBox(width: 12),
              Expanded(flex: 4, child: serverField),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: typeField),
                const SizedBox(width: 12),
                SizedBox(width: 108, child: portField),
              ],
            ),
            const SizedBox(height: 12),
            serverField,
          ],
        );
      },
    );
  }

  Widget _buildSwitchTile(
    BuildContext context, {
    required String title,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final p = context.palette;
    return Material(
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        visualDensity: VisualDensity.standard,
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: p.text,
          ),
        ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final monoStyle = TextStyle(
      fontFamily: RoutaTheme.monoFont,
      fontSize: 13.5,
    );
    const gap = SizedBox(height: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _editing
                      ? context.l10n.edit_node_6b35b5
                      : context.l10n.add_node_manually_a7d8f6,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: _toggleJsonMode,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  foregroundColor: p.accent,
                ),
                child: Text(
                  _jsonMode ? context.l10n.form_ae37a4 : 'JSON',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close_3d24bb,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            TextField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                labelText: context.l10n.node_name_311d55,
                hintText: context.l10n.e_g_japan_iplc_01_b13695,
              ),
            ),
            if (_jsonMode) ...[
              gap,
              Text(
                context.l10n.raw_sing_box_outbound_json_14851f,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _jsonCtrl,
                maxLines: 18,
                minLines: 10,
                keyboardType: TextInputType.multiline,
                style: monoStyle.copyWith(fontSize: 13, height: 1.45),
                decoration: const InputDecoration(
                  alignLabelWithHint: true,
                  hintText:
                      '{"type":"vless","server":"...","server_port":443,...}',
                ),
              ),
            ] else ...[
              gap,
              _buildEndpointFields(context, monoStyle),
              gap,
              TextField(
                controller: _credCtrl,
                textInputAction: TextInputAction.next,
                style: monoStyle,
                decoration: InputDecoration(labelText: _credLabel),
              ),
              if (_needsExtra) ...[
                gap,
                TextField(
                  controller: _extraCtrl,
                  textInputAction: TextInputAction.next,
                  style: monoStyle,
                  decoration: InputDecoration(labelText: _extraLabel),
                ),
              ],
              if (_type == 'wireguard') ...[
                gap,
                TextField(
                  controller: _addressCtrl,
                  textInputAction: TextInputAction.next,
                  style: monoStyle,
                  decoration: InputDecoration(
                    labelText: context.l10n.local_address_3fbb2d,
                    hintText: '172.16.0.2/32',
                  ),
                ),
              ],
              if (_supportsTransport) ...[
                gap,
                DropdownButtonFormField<String>(
                  initialValue: _transport,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.transport_abb6f3,
                  ),
                  items: [
                    for (final t in const [
                      'tcp',
                      'ws',
                      'grpc',
                      'xhttp',
                      'httpupgrade',
                      'http',
                    ])
                      DropdownMenuItem(
                        value: t,
                        child: Text(
                          t == 'http' ? 'H2' : t.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _transport = v);
                  },
                ),
                if (_transport != 'tcp') ...[
                  gap,
                  TextField(
                    controller: _pathCtrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: monoStyle,
                    decoration: InputDecoration(
                      labelText: _transport == 'grpc'
                          ? 'Service Name'
                          : 'Path',
                      hintText: '/',
                    ),
                  ),
                ],
                if (_transport != 'tcp' && _transport != 'grpc') ...[
                  gap,
                  TextField(
                    controller: _hostCtrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: monoStyle,
                    decoration: const InputDecoration(
                      labelText: 'Host',
                      hintText: 'cdn.example.com',
                    ),
                  ),
                ],
              ],
              gap,
              _buildSwitchTile(
                context,
                title: 'TLS',
                value: _tls || _tlsMandatory,
                onChanged: _tlsMandatory
                    ? null
                    : (v) => setState(() => _tls = v),
              ),
              if (_tls || _tlsMandatory) ...[
                gap,
                TextField(
                  controller: _sniCtrl,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: monoStyle,
                  decoration: const InputDecoration(
                    labelText: 'SNI',
                    hintText: 'example.com',
                  ),
                ),
                gap,
                _buildSwitchTile(
                  context,
                  title: context.l10n.insecure_021c57,
                  value: _insecure,
                  onChanged: (v) => setState(() => _insecure = v),
                ),
              ],
            ],
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: p.danger.withValues(alpha: p.isDark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: p.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: p.danger,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  RoutaButton(
                    label: context.l10n.cancel_029402,
                    variant: RoutaButtonVariant.ghost,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  RoutaButton(
                    label: _editing
                        ? context.l10n.save_7921fb
                        : context.l10n.add_node_d81739,
                    icon: Icons.check_rounded,
                    onPressed: _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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
