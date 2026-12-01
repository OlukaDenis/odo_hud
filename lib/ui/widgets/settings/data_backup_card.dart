import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../data/database/isar_service.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/app_job_queue.dart';
import 'settings_section_primitives.dart';

class DataBackupCard extends ConsumerWidget {
  const DataBackupCard({super.key});

  Future<void> _exportAll(BuildContext context) async {
    final trips = await IsarService.instance.getAllTrips();
    if (!context.mounted) return;
    if (trips.isEmpty) {
      _showToast(context, 'No recorded rides to export yet.');
      return;
    }
    unawaited(
      AppJobQueue.instance.enqueueExportCsv(
        trips,
        filterLabel: 'All Rides',
      ),
    );
    _showToast(context, 'Export queued — check notifications when ready.');
  }

  Future<void> _importCsv(BuildContext context) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (!context.mounted || files.isEmpty) return;

    final path = files.first.path;
    if (path == null || path.isEmpty) {
      _showToast(context, 'Unable to read selected file.');
      return;
    }

    unawaited(AppJobQueue.instance.enqueueImportCsv(path));
    _showToast(context, 'Import queued — you\'ll be notified when finished.');
  }

  void _showToast(BuildContext context, String message) {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'Data', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.file_upload_outlined,
              title: 'Export Rides (CSV)',
              onTap: () => _exportAll(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.file_download_outlined,
              title: 'Import Rides (CSV)',
              onTap: () => _importCsv(context),
            ),
          ],
        ),
      ],
    );
  }
}
