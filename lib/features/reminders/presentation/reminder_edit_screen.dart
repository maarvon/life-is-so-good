import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/reminders/presentation/reminders_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:uuid/uuid.dart';

sealed class ReminderEditResult {
  const ReminderEditResult();
}

class ReminderEditSaved extends ReminderEditResult {
  final ReminderEntity reminder;

  const ReminderEditSaved(this.reminder);
}

class ReminderEditDeleted extends ReminderEditResult {
  final String id;

  const ReminderEditDeleted(this.id);
}

/// Text, times and picture of one reminder. Changes nothing itself: it pops
/// with what the caller should store.
class ReminderEditScreen extends StatefulWidget {
  final ReminderEntity? reminder;

  /// Seam for tests: the picker needs a platform channel.
  final Future<String?> Function(ImageSource source)? pickImage;

  const ReminderEditScreen({super.key, this.reminder, this.pickImage});

  @override
  State<ReminderEditScreen> createState() => _ReminderEditScreenState();
}

class _ReminderEditScreenState extends State<ReminderEditScreen> {
  final _log = Logger('ReminderEditScreen');
  final _title = TextEditingController();
  final _message = TextEditingController();
  late List<int> _times = [...?widget.reminder?.times];
  late String? _savedImage = widget.reminder?.imagePath;

  /// A picture chosen here and not stored yet.
  String? _pickedImage;
  bool _saving = false;
  (String, String)? _initialText;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialText != null) return;
    final s = S.of(context);
    _title.text = widget.reminder?.shownTitle(s) ?? '';
    _message.text = widget.reminder?.shownMessage(s) ?? '';
    _initialText = (_title.text, _message.text);
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  bool get _canSave =>
      !_saving &&
      _times.isNotEmpty &&
      (_title.text.trim().isNotEmpty || _message.text.trim().isNotEmpty);

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickTime([int? replacing]) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: replacing == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: replacing ~/ 60, minute: replacing % 60),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _times = ReminderEntity.normalizeTimes([
        for (final time in _times)
          if (time != replacing) time,
        picked.hour * 60 + picked.minute,
      ]);
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final path = widget.pickImage != null
          ? await widget.pickImage!(source)
          : (await ImagePicker().pickImage(source: source))?.path;
      if (path != null && mounted) setState(() => _pickedImage = path);
    } catch (error, stackTrace) {
      _log.warning('Could not pick a picture', error, stackTrace);
      if (mounted) _snack(S.of(context).reminderImageFailedLabel);
    }
  }

  ReminderEntity _build(String id, String? imagePath) {
    final title = _title.text.trim();
    final message = _message.text.trim();
    // Untouched app text keeps following the app language.
    final untouched = (_title.text, _message.text) == _initialText;
    return ReminderEntity(
      id: id,
      title: untouched
          ? widget.reminder?.title
          : title.isEmpty
          ? null
          : title,
      message: untouched ? widget.reminder?.message : message,
      times: _times,
      imagePath: imagePath,
      enabled: widget.reminder?.enabled ?? true,
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final id = widget.reminder?.id ?? const Uuid().v4();
    var image = _savedImage;
    try {
      if (_pickedImage case final picked?) {
        // A new name for each picture, so no cache shows the one before.
        image = await UserImageStorage.importFrom(
          kind: UserImageKind.reminder,
          ownerId: '$id-${DateTime.now().millisecondsSinceEpoch}',
          sourcePath: picked,
        );
      }
    } catch (error, stackTrace) {
      _log.warning('Could not store the picture', error, stackTrace);
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(S.of(context).reminderImageFailedLabel);
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(ReminderEditSaved(_build(id, image)));
    }
  }

  Future<void> _sendTest() async {
    final s = S.of(context);
    final notifications = locator<NotificationService>();
    try {
      final draft = _build('test', null);
      final saved = _savedImage;
      final image =
          _pickedImage ??
          (saved == null ? null : await UserImageStorage.absolutePath(saved));
      if (!await notifications.requestPermission()) {
        if (mounted) _snack(s.notificationsPermissionDeniedSnack);
        return;
      }
      await notifications.showReminderNow(
        title: draft.shownTitle(s),
        body: draft.shownMessage(s),
        imagePath: image != null && await File(image).exists() ? image : null,
        channelName: s.remindersLabel,
        channelDescription: s.remindersChannelDescription,
      );
      if (mounted) _snack(s.reminderTestSentLabel);
    } catch (error, stackTrace) {
      _log.warning('Could not send a test reminder', error, stackTrace);
      if (mounted) _snack(s.remindersFailedLabel);
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.reminderDeleteLabel),
        content: Text(s.reminderDeleteContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.dialogCancelLabel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.dialogDeleteLabel),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(ReminderEditDeleted(widget.reminder!.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasImage = _pickedImage != null || _savedImage != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.reminder == null ? s.reminderAddLabel : s.reminderEditLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.reminder != null)
            Semantics(
              identifier: 'reminder-edit-delete',
              child: IconButton(
                tooltip: s.reminderDeleteLabel,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: _delete,
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Dimens.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              identifier: 'reminder-edit-title',
              child: TextField(
                controller: _title,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: s.reminderTitleLabel),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            Semantics(
              identifier: 'reminder-edit-message',
              child: TextField(
                controller: _message,
                maxLength: 240,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: s.reminderMessageLabel,
                  hintText: s.reminderMessageHint,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: Dimens.spacing16),
            Text(s.reminderTimesLabel, style: textTheme.titleMedium),
            const SizedBox(height: Dimens.spacing4),
            Wrap(
              spacing: Dimens.spacing8,
              children: [
                for (final time in _times)
                  Semantics(
                    identifier: 'reminder-edit-time',
                    child: InputChip(
                      label: Text(formatReminderTime(context, time)),
                      deleteButtonTooltipMessage: s.reminderRemoveTimeLabel,
                      onPressed: () => _pickTime(time),
                      onDeleted: () => setState(() => _times.remove(time)),
                    ),
                  ),
                Semantics(
                  identifier: 'reminder-edit-add-time',
                  child: ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: Text(s.reminderAddTimeLabel),
                    onPressed: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Dimens.spacing16),
            Text(s.reminderImageLabel, style: textTheme.titleMedium),
            const SizedBox(height: Dimens.spacing8),
            if (hasImage)
              ClipRRect(
                borderRadius: Dimens.borderRadiusM,
                child: AspectRatio(
                  aspectRatio: 2,
                  child: _pickedImage != null
                      ? Image.file(
                          File(_pickedImage!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Center(child: Icon(Icons.image_outlined)),
                        )
                      : ReminderImage(relativePath: _savedImage!),
                ),
              ),
            Wrap(
              spacing: Dimens.spacing8,
              children: [
                Semantics(
                  identifier: 'reminder-edit-gallery',
                  child: TextButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(s.mealImagePickFromGallery),
                  ),
                ),
                Semantics(
                  identifier: 'reminder-edit-camera',
                  child: TextButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(s.mealImageTakePhoto),
                  ),
                ),
                if (hasImage)
                  Semantics(
                    identifier: 'reminder-edit-remove-image',
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _pickedImage = null;
                        _savedImage = null;
                      }),
                      icon: const Icon(Icons.close_rounded),
                      label: Text(s.mealImageRemove),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Dimens.spacing24),
            Semantics(
              identifier: 'reminder-edit-test',
              child: OutlinedButton.icon(
                onPressed:
                    _title.text.trim().isEmpty && _message.text.trim().isEmpty
                    ? null
                    : _sendTest,
                icon: const Icon(Icons.notifications_active_outlined),
                label: Text(s.reminderTestLabel),
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            Semantics(
              identifier: 'reminder-edit-save',
              child: FilledButton(
                onPressed: _canSave ? _save : null,
                child: Text(s.buttonSaveLabel),
              ),
            ),
            if (_times.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Dimens.spacing8),
                child: Text(
                  s.reminderNeedsTimeLabel,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
