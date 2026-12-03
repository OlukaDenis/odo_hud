import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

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
    extends ConsumerState<QrPairingScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _scannerController = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handlingScan = false;
  bool _checkingPermission = true;
  bool _hasCameraPermission = false;
  bool _permissionPermanentlyDenied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ensurePermissionAndStart());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_hasCameraPermission) {
      unawaited(_recheckPermissionOnResume());
    }
  }

  Future<void> _recheckPermissionOnResume() async {
    final status = await Permission.camera.status;
    if (!mounted) return;
    if (status.isGranted) {
      setState(() {
        _hasCameraPermission = true;
        _permissionPermanentlyDenied = false;
        _checkingPermission = false;
      });
      await _startScanner();
    }
  }

  Future<void> _ensurePermissionAndStart() async {
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      if (!mounted) return;

      if (status.isGranted) {
        setState(() {
          _hasCameraPermission = true;
          _permissionPermanentlyDenied = false;
          _checkingPermission = false;
        });
        await _startScanner();
      } else {
        setState(() {
          _hasCameraPermission = false;
          _permissionPermanentlyDenied = status.isPermanentlyDenied;
          _checkingPermission = false;
        });
      }
    } catch (_) {
      // Fallback on platforms where permission_handler is unsupported
      if (!mounted) return;
      setState(() {
        _hasCameraPermission = true;
        _permissionPermanentlyDenied = false;
        _checkingPermission = false;
      });
      await _startScanner();
    }
  }

  Future<void> _startScanner() async {
    if (!mounted) return;
    try {
      await _scannerController.start();
    } on MobileScannerException catch (e) {
      if (e.errorCode == MobileScannerErrorCode.controllerAlreadyInitialized) {
        try {
          await _scannerController.stop();
          if (mounted) await _scannerController.start();
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> _retryScanner() async {
    try {
      await _scannerController.stop();
    } catch (_) {}
    await _ensurePermissionAndStart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_scannerController.dispose());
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
      await _startScanner();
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
      await _startScanner();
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

  Widget _buildPermissionDeniedView(HudTheme theme) {
    final primaryColor = theme.primaryColor;
    final onPrimaryColor =
        ThemeData.estimateBrightnessForColor(primaryColor) == Brightness.dark
            ? Colors.white
            : Colors.black;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF16181E),
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.videocam_off_rounded, color: primaryColor, size: 42),
              const SizedBox(height: 14),
              const Text(
                'Camera Permission Required',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _permissionPermanentlyDenied
                    ? 'Camera access is disabled in system settings. Enable Camera permission for OdoHUD to scan the pairing QR code.'
                    : 'Allow camera access so OdoHUD can scan the QR code on your other device.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: onPrimaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    if (_permissionPermanentlyDenied) {
                      await openAppSettings();
                    } else {
                      await _ensurePermissionAndStart();
                    }
                  },
                  child: Text(
                    _permissionPermanentlyDenied
                        ? 'Open App Settings'
                        : 'Grant Camera Permission',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScannerErrorView(
    HudTheme theme,
    MobileScannerException error,
  ) {
    if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
      return _buildPermissionDeniedView(theme);
    }

    final primaryColor = theme.primaryColor;
    final onPrimaryColor =
        ThemeData.estimateBrightnessForColor(primaryColor) == Brightness.dark
            ? Colors.white
            : Colors.black;

    final detailParts = <String>[
      error.errorCode.name,
      if (error.errorDetails?.code case final String code when code.isNotEmpty)
        code,
      if (error.errorDetails?.message case final String msg when msg.isNotEmpty)
        msg,
    ];

    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF16181E),
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.criticalRed,
                  size: 42,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Unable to Start Camera',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.errorCode.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                if (detailParts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    detailParts.join(' • '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: onPrimaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _retryScanner,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text(
                      'Retry Camera',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
      body: _checkingPermission
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : !_hasCameraPermission
              ? _buildPermissionDeniedView(theme)
              : Stack(
                  children: [
                    MobileScanner(
                      controller: _scannerController,
                      onDetect: _onDetect,
                      errorBuilder: (context, error, child) =>
                          _buildScannerErrorView(theme, error),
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
