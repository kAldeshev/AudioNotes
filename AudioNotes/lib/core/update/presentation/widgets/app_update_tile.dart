import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/l10n/l10n.dart';
import '../../app_update_service.dart';

class AppUpdateTile extends StatefulWidget {
  final int currentBuild;
  final String packageName;

  /// Checks at once instead of waiting for a tap.
  final bool checkOnOpen;

  const AppUpdateTile({
    super.key,
    required this.currentBuild,
    required this.packageName,
    this.checkOnOpen = false,
  });

  @override
  State<AppUpdateTile> createState() => _AppUpdateTileState();
}

class _AppUpdateTileState extends State<AppUpdateTile> {
  late final AppUpdateService _service;
  File? _downloadedApk;
  String? _status;
  double? _progress;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _service = AppUpdateService();
    _isBusy = true;
    _restoreDownloadedUpdate().then((_) {
      if (mounted && widget.checkOnOpen) _handlePressed();
    });
  }

  Future<void> _restoreDownloadedUpdate() async {
    try {
      final cached = await _service.loadCachedUpdate(
        packageName: widget.packageName,
        currentBuild: widget.currentBuild,
      );
      if (!mounted || cached == null) return;
      setState(() {
        _downloadedApk = cached.apk;
        _status = tr('Version {0} downloaded. Ready to install.',
            {'0': cached.manifest.versionName});
      });
    } catch (_) {
      // A missing or invalid cached package should not block update checks.
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _handlePressed() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _progress = null;
      _status = _downloadedApk == null
          ? tr('Checking for updates…')
          : tr('Opening installer…');
    });

    try {
      if (_downloadedApk != null) {
        final launched = await _service.install(_downloadedApk!);
        if (mounted) {
          setState(() {
            _status = launched
                ? tr('Android installer opened.')
                : tr(
                    'Allow installs from AudioNotes, then tap Install update.');
          });
        }
        return;
      }

      final update = await _service.checkForUpdate(
        currentBuild: widget.currentBuild,
        packageName: widget.packageName,
      );
      if (update == null) {
        if (mounted) {
          setState(() => _status = tr('You’re using the latest version.'));
        }
        return;
      }

      if (!mounted) return;
      final shouldDownload = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title:
              Text(tr('Version {0} is available', {'0': update.versionName})),
          content: Text(
            switch (update.notes(russian: L10n.isRussian)) {
              '' => tr('Download and install this update?'),
              final notes => notes,
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Later')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Download')),
            ),
          ],
        ),
      );
      if (shouldDownload != true || !mounted) return;

      setState(() {
        _status = tr('Downloading update…');
        _progress = 0;
      });
      final apk = await _service.download(
        update,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _status =
                progress == null ? 'Verifying update…' : 'Downloading update…';
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedApk = apk;
        _status = tr('Opening Android installer…');
      });
      final launched = await _service.install(apk);
      if (mounted) {
        setState(() {
          _status = launched
              ? tr('Android installer opened.')
              : tr('Allow installs from AudioNotes, then tap Install update.');
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _status = error.code == 'signature_mismatch'
              ? tr('APK saved, but Android found a signing-key conflict.')
              : error.code == 'package_mismatch'
                  ? tr('Downloaded APK belongs to a different app package.')
                  : _downloadedApk != null
                      ? tr('APK is saved. Tap Install update to try again.')
                      : 'Could not open Android installer: ${error.message ?? error.code}';
          _progress = null;
        });
        if (error.code == 'signature_mismatch') {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(tr('Update cannot be installed')),
              content: Text(
                '${error.message ?? tr('The installed app and update use different signing keys.')}\n\n'
                '${tr('Android only accepts an update signed with the same key. ')}'
                '${tr('The downloaded APK is kept. Uninstalling the current app may erase its local tasks; export a backup first.')}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = _downloadedApk != null
              ? tr('APK is saved. Tap Install update to try again.')
              : tr(
                  'Update check failed. Check your connection and GitHub Releases setup.');
          _progress = null;
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          leading: Icon(Icons.system_update_alt_rounded, color: colors.primary),
          title: Text(tr('App updates')),
          subtitle: Text(
            _status ?? tr('Check for a newer version'),
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
          trailing: _isBusy && _progress == null
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : FilledButton.tonal(
                  onPressed: _isBusy ? null : _handlePressed,
                  child: Text(
                    _downloadedApk == null ? tr('Check') : tr('Install update'),
                  ),
                ),
        ),
        if (_isBusy && _progress != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: LinearProgressIndicator(value: _progress),
          ),
      ],
    );
  }
}
