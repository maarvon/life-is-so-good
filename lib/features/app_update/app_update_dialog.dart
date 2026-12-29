import 'dart:io';

import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/features/app_update/app_update_service.dart';
import 'package:opennutritracker/generated/l10n.dart';

final _log = Logger('AppUpdateDialog');
bool _checkedThisRun = false;

/// Checks once per launch and speaks up only when there is something new.
Future<void> checkForUpdateOnLaunch(BuildContext context) async {
  if (!AppUpdateService.isAvailable || _checkedThisRun) return;
  _checkedThisRun = true;
  final service = AppUpdateService();
  try {
    final update = await service.check();
    if (update == null || !context.mounted) return;
    await showAppUpdateDialog(context, service, update);
  } catch (e) {
    // Offline is an ordinary way to open this app.
    _log.fine('Launch update check failed: $e');
  }
}

/// The settings entry: always answers, whatever the outcome.
Future<void> checkForUpdateManually(
  BuildContext context, {
  AppUpdateService? service,
}) async {
  final updates = service ?? AppUpdateService();
  final messenger = ScaffoldMessenger.of(context);
  final s = S.of(context);
  try {
    final update = await updates.check();
    if (!context.mounted) return;
    if (update == null) {
      messenger.showSnackBar(SnackBar(content: Text(s.appUpdateNoneLabel)));
      return;
    }
    await showAppUpdateDialog(context, updates, update);
  } catch (e) {
    _log.warning('Update check failed: $e');
    messenger.showSnackBar(
      SnackBar(content: Text(s.appUpdateCheckFailedLabel)),
    );
  }
}

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateService service,
  AppUpdate update,
) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _AppUpdateDialog(service: service, update: update),
);

enum _Stage { offer, downloading, permission, ready, failed }

class _AppUpdateDialog extends StatefulWidget {
  final AppUpdateService service;
  final AppUpdate update;

  const _AppUpdateDialog({required this.service, required this.update});

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  _Stage _stage = _Stage.offer;
  double? _progress;
  File? _file;

  Future<void> _start() async {
    setState(() {
      _stage = _Stage.downloading;
      _progress = null;
    });
    try {
      _file = await widget.service.download(
        widget.update,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      await _install();
    } catch (e) {
      _log.warning('Update failed: $e');
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  Future<void> _install() async {
    try {
      if (!await widget.service.canInstall()) {
        if (mounted) setState(() => _stage = _Stage.permission);
        return;
      }
      if (mounted) setState(() => _stage = _Stage.ready);
      await widget.service.install(_file!);
    } catch (e) {
      _log.warning('Could not open the installer: $e');
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.appUpdateTitle(widget.update.versionName)),
      content: SingleChildScrollView(
        child: switch (_stage) {
          _Stage.offer => Text(
            [
              if (widget.update.notes.isNotEmpty) widget.update.notes,
              s.appUpdateKeepsDataLabel,
            ].join('\n\n'),
          ),
          _Stage.downloading => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.appUpdateDownloadingLabel),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _progress),
            ],
          ),
          _Stage.permission => Text(s.appUpdatePermissionLabel),
          _Stage.ready => Text(s.appUpdateReadyLabel),
          _Stage.failed => Text(s.appUpdateFailedLabel),
        },
      ),
      actions: [
        if (_stage != _Stage.downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s.appUpdateLaterLabel),
          ),
        if (_stage == _Stage.offer || _stage == _Stage.failed)
          FilledButton(onPressed: _start, child: Text(s.appUpdateActionLabel)),
        if (_stage == _Stage.permission)
          TextButton(
            onPressed: widget.service.openInstallPermission,
            child: Text(s.appUpdateOpenPermissionLabel),
          ),
        if (_stage == _Stage.permission || _stage == _Stage.ready)
          FilledButton(
            onPressed: _install,
            child: Text(s.appUpdateInstallLabel),
          ),
      ],
    );
  }
}
