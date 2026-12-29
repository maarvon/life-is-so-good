import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_style.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Adds a habit, or edits [habit].
Future<void> showHabitEditSheet(BuildContext context, [HabitEntity? habit]) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => HabitEditSheet(habit: habit),
    );

class HabitEditSheet extends StatefulWidget {
  final HabitEntity? habit;

  const HabitEditSheet({super.key, this.habit});

  @override
  State<HabitEditSheet> createState() => _HabitEditSheetState();
}

class _HabitEditSheetState extends State<HabitEditSheet> {
  final _name = TextEditingController();
  late String _iconKey = widget.habit?.iconKey ?? defaultHabitIconKey;
  late Set<HabitSlot> _slots = {
    ...widget.habit?.slots ?? const {HabitSlot.anytime},
  };
  String? _initialTitle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialTitle == null) {
      _initialTitle = widget.habit?.title(context) ?? '';
      _name.text = _initialTitle!;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// "Once a day" and the times of day exclude each other.
  void _toggle(HabitSlot slot) => setState(() {
    if (slot == HabitSlot.anytime) {
      _slots = {HabitSlot.anytime};
      return;
    }
    _slots.remove(HabitSlot.anytime);
    if (!_slots.remove(slot)) _slots.add(slot);
    if (_slots.isEmpty) _slots = {HabitSlot.anytime};
  });

  void _save() {
    final name = _name.text.trim();
    locator<HabitsBloc>().add(
      HabitSaved(
        existing: widget.habit,
        // An untouched suggested title keeps following the app language.
        name: name == _initialTitle ? widget.habit?.name : name,
        iconKey: _iconKey,
        slots: _slots,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = habitPalette(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Dimens.spacing20,
          0,
          Dimens.spacing20,
          Dimens.spacing24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.habit == null ? s.habitAddLabel : s.habitEditLabel,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: Dimens.spacing16),
            Semantics(
              identifier: 'habit-edit-name',
              child: TextField(
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: s.habitNameLabel),
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            Text(s.habitTimesLabel, style: textTheme.labelLarge),
            Wrap(
              spacing: Dimens.spacing8,
              children: [
                for (final slot in HabitSlot.values)
                  Semantics(
                    identifier: 'habit-edit-slot-${slot.name}',
                    child: FilterChip(
                      label: Text(slot.label(context)),
                      selected: _slots.contains(slot),
                      selectedColor: palette.fill,
                      checkmarkColor: palette.onFill,
                      labelStyle: TextStyle(
                        color: _slots.contains(slot)
                            ? palette.onFill
                            : palette.textStrong,
                      ),
                      onSelected: (_) => _toggle(slot),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Dimens.spacing16),
            Text(s.habitIconLabel, style: textTheme.labelLarge),
            const SizedBox(height: Dimens.spacing4),
            Wrap(
              children: [
                for (final key in habitIconKeys)
                  Semantics(
                    identifier: 'habit-edit-icon-$key',
                    selected: key == _iconKey,
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: key == _iconKey ? palette.fill : null,
                      ),
                      onPressed: () => setState(() => _iconKey = key),
                      icon: HabitIcon(
                        iconKey: key,
                        color: key == _iconKey
                            ? palette.onFill
                            : palette.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Dimens.spacing16),
            ValueListenableBuilder(
              valueListenable: _name,
              builder: (context, value, _) => Semantics(
                identifier: 'habit-edit-save',
                child: FilledButton(
                  onPressed: value.text.trim().isEmpty ? null : _save,
                  child: Text(s.buttonSaveLabel),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
