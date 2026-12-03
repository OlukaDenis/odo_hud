import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/hud_theme.dart';
import '../../../providers/sync_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/sync/e2ee_service.dart';

class QrPairingScannerScreen extends ConsumerStatefulWidget {
  const QrPairingScannerScreen({super.key});

  @override
  ConsumerState<QrPairingScannerScreen> createState() =>
      _QrPairingScannerScreenState();
}

class _QrPairingScannerScreenState
    extends ConsumerState<QrPairingScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _handlingScan = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handlingScan) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;

    final qr = QrPairingPayload.tryParse(raw);
    if (qr == null) return;

    setState(() => _handlingScan = true);
    HapticFeedback.mediumImpact();
    await _scannerController.stop();

    final safetyCode = await E2eeService.computeSafetyCode(
      Uint8List.fromList(base64Decode(qr.companionSignPubB64)),
      Uint8List.fromList(base64Decode(qr.companionDhPubB64)),
    );

    if (!mounted) return;
    final approved = await _showConfirmDialog(qr, safetyCode);
    if (!mounted) return;

    if (approved != true) {
      setState(() => _handlingScan = false);
      await _scannerController.start();
      return;
    }

    try {
      final linked = await ref.read(syncProvider.notifier).approvePairing(qr);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E1E1E),
          content: Text(
            'Linked ${linked.deviceName}! Encrypting & syncing trips...',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.criticalRed,
          content: Text('Pairing failed: $e'),
        ),
      );
      setState(() => _handlingScan = false);
      await _scannerController.start();
    }
  }

  Future<bool?> _showConfirmDialog(QrPairingPayload qr, String safetyCode) {
    final theme = ref.read(hudThemeProvider);
    final primaryColor = theme.primaryColor;
    final onPrimaryColor =
        ThemeData.estimateBrightnessForColor(primaryColor) == Brightness.dark
            ? Colors.white
            : Colors.black;
    final formattedCode = '${safetyCode.substring(0, 3)} ${safetyCode.substring(3)}';

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.isDarkMode ? const Color(0xFF16181E) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Authorize Device?',
          style: TextStyle(color: theme.textColor, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Confirm this 6-digit safety code matches the other device before authorizing:',
              style: TextStyle(color: theme.subtitleColor, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                formattedCode,
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: theme.subtitleColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: onPrimaryColor,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Authorize & Sync', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Scan Device QR',
          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.primaryColor, width: 3),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 40,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              ),
              child: const Text(
                'Point your camera at the QR code on your other device to establish an end-to-end encrypted link.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
