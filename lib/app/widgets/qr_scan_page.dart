import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n.dart';
import '../theme/routa_theme.dart';

/// Pushes the camera QR scanner and resolves to the first decoded text.
Future<String?> scanQrCode(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => const QrScanPage()),
  );
}

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        _handled = true;
        HapticFeedback.lightImpact();
        _controller.stop();
        Navigator.of(context).pop(value);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(context.l10n.scan_to_import_5cc38b),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final canToggle = state.isRunning &&
                  state.torchState != TorchState.unavailable;
              final on = state.torchState == TorchState.on;
              return IconButton(
                tooltip: context.l10n.flashlight_639cac,
                onPressed: canToggle ? () => _controller.toggleTorch() : null,
                icon: Icon(on ? Icons.flash_on_rounded : Icons.flash_off_rounded),
              );
            },
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 42),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.unable_to_open_camera_check_camera_p_6f98db,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error.errorDetails?.message ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.tonalIcon(
                        onPressed: () => _controller.start(),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.l10n.retry_303964),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
                border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 2),
                boxShadow: [BoxShadow(color: p.accent.withValues(alpha: 0.25), blurRadius: 24, spreadRadius: 4)],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
            child: Text(
              context.l10n.point_at_a_subscription_or_node_qr_c_aea5b4,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
