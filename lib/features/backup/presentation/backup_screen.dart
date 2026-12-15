import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/di/providers.dart';
import '../../sessions/presentation/session_providers.dart';
import '../data/backup_service.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(appDatabaseProvider));
});

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Your data lives only on this device. Export a backup file you '
                'can keep safe or move to a new phone, then import it to restore.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Export', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Saves everything (workouts, exercises, templates, body log) to '
            'a JSON file.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.download),
            label: const Text('Export data'),
          ),
          const SizedBox(height: 12),
          Text(
            'A plain-text summary of every workout and food entry by day — '
            'readable by a person (or an AI) without needing to parse the '
            'JSON file above. Can\'t be imported back; it\'s for reading.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy ? null : _exportReadable,
            icon: const Icon(Icons.article_outlined),
            label: const Text('Export readable summary'),
          ),
          const SizedBox(height: 28),
          Text('Import', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Restores from a backup file. This REPLACES all data currently '
            'on this device.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy ? null : _import,
            icon: const Icon(Icons.upload_file),
            label: const Text('Import data'),
          ),
          if (_busy) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final json = await ref.read(backupServiceProvider).exportJson();
      final bytes = Uint8List.fromList(utf8.encode(json));
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      // saveAs (not saveFile) opens the system "Save As" picker so the user
      // chooses the destination themselves — saveFile silently writes into
      // the app-private folder (Android/data/.../files), which is hard to
      // find in a normal file manager.
      final savedPath = await FileSaver.instance.saveAs(
        name: 'gymtracker_backup_$stamp',
        bytes: bytes,
        fileExtension: 'json',
        mimeType: MimeType.json,
      );
      if (savedPath == null) {
        // User cancelled the save dialog.
        return;
      }
      _snack('Backup saved');
    } catch (e) {
      _snack('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportReadable() async {
    setState(() => _busy = true);
    try {
      final text = await ref
          .read(backupServiceProvider)
          .exportReadableSummary();
      final bytes = Uint8List.fromList(utf8.encode(text));
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final savedPath = await FileSaver.instance.saveAs(
        name: 'gymtracker_summary_$stamp',
        bytes: bytes,
        fileExtension: 'txt',
        mimeType: MimeType.text,
      );
      if (savedPath == null) return; // cancelled
      _snack('Summary saved');
    } catch (e) {
      _snack('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    const group = XTypeGroup(label: 'Backup', extensions: ['json']);
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file == null) return;
    final jsonStr = await file.readAsString();

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Replace all data?'),
        content: const Text(
          'Importing will delete everything currently on this device and '
          'replace it with the backup. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).importJson(jsonStr);
      // The backup may hold abandoned workouts: re-run the start-up cleanup
      // (update-only) so they show in history right away.
      ref.invalidate(abandonedSessionsCleanupProvider);
      _snack('Backup imported');
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Import failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}
