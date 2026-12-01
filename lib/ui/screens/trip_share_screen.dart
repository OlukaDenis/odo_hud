import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';
import '../../providers/theme_provider.dart';
import '../../services/native_hud_service.dart';
import '../widgets/minimal_route_map_preview.dart';
import '../widgets/onboarding_progress_dots.dart';

enum _ShareTemplateStyle {
  obsidianRoute('Obsidian Route', 4 / 5),
  editorialLight('Editorial Light', 4 / 5),
  storyPoster('Story Poster', 9 / 16),
  minimalTrace('Minimal Trace', 1 / 1);

  final String label;
  final double aspectRatio;
  const _ShareTemplateStyle(this.label, this.aspectRatio);
}

/// Social Trip Share Card Studio (`/history/share`):
/// Lets users swipe between 4 vector-map poster templates, then Download to
/// gallery (`Pictures/OdoHUD/`), Share via OS sheet, or Copy summary to clipboard.
class TripShareScreen extends ConsumerStatefulWidget {
  final TripRecord trip;

  const TripShareScreen({super.key, required this.trip});

  @override
  ConsumerState<TripShareScreen> createState() => _TripShareScreenState();
}

class _TripShareScreenState extends ConsumerState<TripShareScreen> {
  final PageController _pageController = PageController(viewportFraction: 0.88);
  final List<GlobalKey> _posterKeys = List.generate(
    _ShareTemplateStyle.values.length,
    (_) => GlobalKey(),
  );

  int _currentIndex = 0;
  bool _isExporting = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<Uint8List?> _captureCurrentPoster() async {
    final key = _posterKeys[_currentIndex];
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _downloadPoster() async {
    if (_isExporting) return;
    HapticFeedback.selectionClick();
    setState(() => _isExporting = true);
    try {
      final bytes = await _captureCurrentPoster();
      if (bytes == null) {
        if (mounted) _showToast('Could not render poster image.');
        return;
      }
      final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'odohud_trip_$stamp.png';
      final saved = await NativeHudService.instance.saveImageToGallery(
        fileName: fileName,
        pngBytes: bytes,
      );

      String pathMsg;
      if (saved != null && (saved['displayPath']?.isNotEmpty ?? false)) {
        pathMsg = 'Saved to ${saved['displayPath']}';
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes, flush: true);
        pathMsg = 'Saved poster image';
      }
      if (mounted) _showToast(pathMsg);
    } catch (e) {
      if (mounted) _showToast('Download failed: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _sharePoster() async {
    if (_isExporting) return;
    HapticFeedback.selectionClick();
    setState(() => _isExporting = true);
    try {
      final bytes = await _captureCurrentPoster();
      if (bytes == null) {
        if (mounted) _showToast('Could not render poster image.');
        return;
      }
      final dir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final file = File('${dir.path}/odohud_share_$stamp.png');
      await file.writeAsBytes(bytes, flush: true);

      final title = widget.trip.title.isEmpty ? 'OdoHUD Trip' : widget.trip.title;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          subject: title,
          text: '$title · Tracked with OdoHUD',
        ),
      );
    } catch (e) {
      if (mounted) _showToast('Share failed: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _copySummary(bool isMetric) async {
    HapticFeedback.selectionClick();
    final trip = widget.trip;
    final dist = isMetric
        ? trip.distanceKm
        : UnitConverter.kmToMiles(trip.distanceKm);
    final avg = isMetric
        ? trip.avgSpeedKmh
        : UnitConverter.kmhToMph(trip.avgSpeedKmh);
    final top = isMetric
        ? trip.topSpeedKmh
        : UnitConverter.kmhToMph(trip.topSpeedKmh);
    final distUnit = isMetric ? 'km' : 'mi';
    final speedUnit = isMetric ? 'km/h' : 'mph';
    final timeStr = UnitConverter.formatMovingTime(
      trip.movingDurationSeconds > 0
          ? trip.movingDurationSeconds
          : trip.durationSeconds,
    );
    final title = trip.title.isEmpty ? 'Recorded Trip' : trip.title;
    final dateStr = DateFormat('MMM d, yyyy').format(trip.startTime);

    final summary = '$title (${trip.resolvedRideMode.label} · $dateStr)\n'
        'Distance: ${dist.toStringAsFixed(2)} $distUnit\n'
        'Time: $timeStr\n'
        'Avg: ${avg.toStringAsFixed(1)} $speedUnit · Peak: ${top.toStringAsFixed(1)} $speedUnit\n'
        'Tracked with OdoHUD';

    await Clipboard.setData(ClipboardData(text: summary));
    if (mounted) _showToast('Trip summary copied to clipboard');
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1E1E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;
    final currentTemplate = _ShareTemplateStyle.values[_currentIndex];

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: theme.textColor,
            size: 19,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop();
          },
        ),
        title: Text(
          'Share Trip',
          style: theme.getTelemetryTextStyle(
            fontSize: 19,
            color: theme.textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Swipeable Poster Templates
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _ShareTemplateStyle.values.length,
                onPageChanged: (index) {
                  HapticFeedback.selectionClick();
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  final style = _ShareTemplateStyle.values[index];
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: RepaintBoundary(
                        key: _posterKeys[index],
                        child: AspectRatio(
                          aspectRatio: style.aspectRatio,
                          child: _TripPosterCard(
                            trip: widget.trip,
                            theme: theme,
                            isMetric: isMetric,
                            style: style,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Template Label + Progress Dots
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    currentTemplate.label,
                    style: TextStyle(
                      color: theme.subtitleColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OnboardingProgressDots(
                    count: _ShareTemplateStyle.values.length,
                    currentIndex: _currentIndex,
                    activeColor: theme.speedNormal,
                    inactiveColor: theme.textColor.withValues(alpha: 0.2),
                  ),
                ],
              ),
            ),

            // Bottom 3-Action Bar: Download, Share, Copy
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                border: Border(
                  top: BorderSide(
                    color: theme.textColor.withValues(
                      alpha: theme.isDarkMode ? 0.08 : 0.07,
                    ),
                    width: 0.8,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      theme: theme,
                      icon: Icons.download_rounded,
                      label: 'Download',
                      isPrimary: false,
                      onTap: _isExporting ? null : _downloadPoster,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildActionButton(
                      theme: theme,
                      icon: Icons.ios_share_rounded,
                      label: 'Share',
                      isPrimary: true,
                      onTap: _isExporting ? null : _sharePoster,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildActionButton(
                      theme: theme,
                      icon: Icons.copy_rounded,
                      label: 'Copy',
                      isPrimary: false,
                      onTap: _isExporting ? null : () => _copySummary(isMetric),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required HudTheme theme,
    required IconData icon,
    required String label,
    required bool isPrimary,
    required VoidCallback? onTap,
  }) {
    final accent = theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;

    return SizedBox(
      height: 46,
      child: isPrimary
          ? ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
              ),
              onPressed: onTap,
              icon: _isExporting
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: onAccent,
                      ),
                    )
                  : Icon(icon, size: 17, color: onAccent),
              label: Text(
                label,
                style: TextStyle(
                  color: onAccent,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: theme.cardBorderSide,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
              ),
              onPressed: onTap,
              icon: Icon(icon, size: 17),
              label: Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
    );
  }
}

class _TripPosterCard extends StatelessWidget {
  final TripRecord trip;
  final HudTheme theme;
  final bool isMetric;
  final _ShareTemplateStyle style;

  const _TripPosterCard({
    required this.trip,
    required this.theme,
    required this.isMetric,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = style == _ShareTemplateStyle.editorialLight;
    final bgColor = isLight ? const Color(0xFFF4F6FA) : const Color(0xFF090C12);
    final fgColor = isLight ? const Color(0xFF11151C) : Colors.white;
    final mutedColor = isLight
        ? const Color(0xFF5A6475)
        : Colors.white.withValues(alpha: 0.65);

    final dist = isMetric
        ? trip.distanceKm
        : UnitConverter.kmToMiles(trip.distanceKm);
    final avg = isMetric
        ? trip.avgSpeedKmh
        : UnitConverter.kmhToMph(trip.avgSpeedKmh);
    final peak = isMetric
        ? trip.topSpeedKmh
        : UnitConverter.kmhToMph(trip.topSpeedKmh);
    final distUnit = isMetric ? 'km' : 'mi';
    final speedUnit = isMetric ? 'km/h' : 'mph';
    final durationSec = trip.movingDurationSeconds > 0
        ? trip.movingDurationSeconds
        : trip.durationSeconds;
    final timeStr = UnitConverter.formatCompactTime(durationSec);
    final dateStr = DateFormat('MMM d, yyyy').format(trip.startTime);
    final mode = trip.resolvedRideMode;
    final title = trip.title.isEmpty ? 'Recorded Trip' : trip.title;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(
            color: fgColor.withValues(alpha: 0.12),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Vector Map + Route Line Background
            MinimalRouteMapPreview(
              routePoints: trip.routePoints,
              theme: theme,
              forceDark: !isLight,
              backgroundColor: bgColor,
              strokeWidth: style == _ShareTemplateStyle.minimalTrace ? 3.2 : 2.8,
              padding: style == _ShareTemplateStyle.storyPoster ? 38 : 28,
            ),

            // Top & Bottom Scrim Gradients so summary text stays ultra-legible
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bgColor.withValues(alpha: 0.88),
                      bgColor.withValues(alpha: 0.08),
                      bgColor.withValues(alpha: 0.14),
                      bgColor.withValues(alpha: 0.94),
                    ],
                    stops: const [0.0, 0.28, 0.62, 1.0],
                  ),
                ),
              ),
            ),

            // Overlay Summary Content
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Mode + Title + Date + Brand Mark
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(mode.icon, size: 14, color: mutedColor),
                                const SizedBox(width: 5),
                                Text(
                                  dateStr,
                                  style: TextStyle(
                                    color: mutedColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fgColor,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: fgColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'OdoHUD',
                          style: TextStyle(
                            color: fgColor.withValues(alpha: 0.85),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Hero Distance (for Minimal Trace / Story Poster)
                  if (style == _ShareTemplateStyle.minimalTrace ||
                      style == _ShareTemplateStyle.storyPoster) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          dist.toStringAsFixed(2),
                          style: TextStyle(
                            color: fgColor,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.0,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          distUnit,
                          style: TextStyle(
                            color: mutedColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Bottom Telemetry Strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: (isLight ? Colors.white : const Color(0xFF121620))
                          .withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                      border: Border.all(
                        color: fgColor.withValues(alpha: 0.1),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        if (style == _ShareTemplateStyle.obsidianRoute ||
                            style == _ShareTemplateStyle.editorialLight) ...[
                          _statCol(
                            label: 'DISTANCE',
                            value: '${dist.toStringAsFixed(1)} $distUnit',
                            fg: fgColor,
                            muted: mutedColor,
                          ),
                          _vDiv(fgColor),
                        ],
                        _statCol(
                          label: 'TIME',
                          value: timeStr,
                          fg: fgColor,
                          muted: mutedColor,
                        ),
                        _vDiv(fgColor),
                        _statCol(
                          label: 'AVG',
                          value: '${avg.toStringAsFixed(0)} $speedUnit',
                          fg: fgColor,
                          muted: mutedColor,
                        ),
                        _vDiv(fgColor),
                        _statCol(
                          label: 'PEAK',
                          value: '${peak.toStringAsFixed(0)} $speedUnit',
                          fg: fgColor,
                          muted: mutedColor,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCol({
    required String label,
    required String value,
    required Color fg,
    required Color muted,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: muted,
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _vDiv(Color fg) {
    return Container(
      width: 0.7,
      height: 22,
      color: fg.withValues(alpha: 0.12),
    );
  }
}
