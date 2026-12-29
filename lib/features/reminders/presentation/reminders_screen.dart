import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/reminders/presentation/bloc/reminders_bloc.dart';
import 'package:opennutritracker/features/reminders/presentation/reminder_edit_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';

String formatReminderTime(BuildContext context, int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        locator<RemindersBloc>()..add(const RemindersLoadRequested()),
    child: const _RemindersView(),
  );
}

class _RemindersView extends StatefulWidget {
  const _RemindersView();

  @override
  State<_RemindersView> createState() => _RemindersViewState();
}

class _RemindersViewState extends State<_RemindersView>
    with WidgetsBindingObserver {
  RemindersBloc get _bloc => context.read<RemindersBloc>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the system settings, the permission may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _bloc.add(const RemindersLoadRequested());
    }
  }

  Future<void> _save(ReminderEntity reminder) async {
    final bloc = _bloc;
    if (reminder.enabled) {
      try {
        // Refusing still saves it: the screen then says what is missing.
        await locator<NotificationService>().requestPermission();
      } catch (_) {}
    }
    bloc.add(ReminderSaved(reminder));
  }

  Future<void> _edit([ReminderEntity? reminder]) async {
    final bloc = _bloc;
    final result = await Navigator.of(context).push(
      MaterialPageRoute<ReminderEditResult>(
        builder: (_) => ReminderEditScreen(reminder: reminder),
      ),
    );
    switch (result) {
      case null:
        break;
      case ReminderEditSaved(reminder: final saved):
        await _save(saved);
      case ReminderEditDeleted(:final id):
        bloc.add(ReminderDeleted(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.remindersLabel)),
      floatingActionButton: Semantics(
        identifier: 'reminders-add',
        child: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add),
          label: Text(s.reminderAddLabel),
        ),
      ),
      body: BlocBuilder<RemindersBloc, RemindersState>(
        builder: (context, state) {
          final reminders = state.reminders;
          if (reminders == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Dimens.spacing16,
              Dimens.spacing8,
              Dimens.spacing16,
              96,
            ),
            children: [
              if (!state.allowed)
                _Notice(
                  text: s.remindersBlockedLabel,
                  action: s.remindersOpenSettingsLabel,
                  onAction: () =>
                      locator<NotificationService>().openSystemSettings(),
                )
              else if (state.scheduleFailed)
                _Notice(
                  text: s.remindersFailedLabel,
                  action: s.remindersRetryLabel,
                  onAction: () => _bloc.add(const RemindersLoadRequested()),
                ),
              if (reminders.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Dimens.spacing24),
                  child: Text(
                    s.remindersEmptyLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final reminder in reminders)
                Padding(
                  padding: const EdgeInsets.only(bottom: Dimens.spacing12),
                  child: _ReminderCard(
                    reminder: reminder,
                    onTap: () => _edit(reminder),
                    onToggled: (value) => _save(reminder.withEnabled(value)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onAction;

  const _Notice({
    required this.text,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Dimens.spacing12),
    child: AppCard(
      padding: const EdgeInsets.all(Dimens.spacing16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          Semantics(
            identifier: 'reminders-notice-action',
            child: TextButton(onPressed: onAction, child: Text(action)),
          ),
        ],
      ),
    ),
  );
}

class _ReminderCard extends StatelessWidget {
  final ReminderEntity reminder;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggled;

  const _ReminderCard({
    required this.reminder,
    required this.onTap,
    required this.onToggled,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = Theme.of(context).brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final message = reminder.shownMessage(s);
    return AppCard(
      child: Semantics(
        identifier: 'reminder-open',
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Dimens.spacing16),
            child: Row(
              children: [
                if (reminder.imagePath case final path?) ...[
                  ClipRRect(
                    borderRadius: Dimens.borderRadiusS,
                    child: SizedBox.square(
                      dimension: Dimens.mealThumb,
                      child: ReminderImage(relativePath: path),
                    ),
                  ),
                  const SizedBox(width: Dimens.spacing12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.shownTitle(s),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                      if (message.isNotEmpty)
                        Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: palette.textMuted,
                          ),
                        ),
                      const SizedBox(height: Dimens.spacing4),
                      Text(
                        reminder.times
                            .map((time) => formatReminderTime(context, time))
                            .join(' · '),
                        style: textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Dimens.spacing8),
                Semantics(
                  identifier: 'reminder-enabled',
                  label: reminder.shownTitle(s),
                  child: Switch(value: reminder.enabled, onChanged: onToggled),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A saved reminder picture, or a plain icon when its file is gone.
class ReminderImage extends StatefulWidget {
  final String relativePath;

  const ReminderImage({super.key, required this.relativePath});

  @override
  State<ReminderImage> createState() => _ReminderImageState();
}

class _ReminderImageState extends State<ReminderImage> {
  late Future<String> _path = UserImageStorage.absolutePath(
    widget.relativePath,
  );

  @override
  void didUpdateWidget(ReminderImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.relativePath != widget.relativePath) {
      _path = UserImageStorage.absolutePath(widget.relativePath);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _path,
    builder: (context, snapshot) => snapshot.hasData
        ? Image.file(
            File(snapshot.data!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.image_outlined)),
          )
        : const SizedBox.expand(),
  );
}
