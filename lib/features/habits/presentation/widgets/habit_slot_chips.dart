import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_style.dart';

/// The slots of [habit] on [day] as labelled chips that mark them done.
class HabitSlotChips extends StatelessWidget {
  final HabitEntity habit;
  final DateTime day;
  final DateTime today;

  const HabitSlotChips({
    super.key,
    required this.habit,
    required this.day,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final palette = habitPalette(context);
    final slots = habit.slotsOn(day, today);
    final done = habit.doneOn(day, today);
    return Wrap(
      spacing: Dimens.spacing8,
      children: [
        for (final slot in HabitSlot.values)
          if (slots.contains(slot))
            Semantics(
              identifier: 'habit-slot-${slot.name}',
              child: FilterChip(
                avatar: done.contains(slot)
                    ? null
                    : Icon(slot.icon, size: 18, color: palette.textMuted),
                label: Text(slot.label(context)),
                selected: done.contains(slot),
                selectedColor: palette.fill,
                checkmarkColor: palette.onFill,
                labelStyle: TextStyle(
                  color: done.contains(slot)
                      ? palette.onFill
                      : palette.textStrong,
                ),
                onSelected: (_) => locator<HabitsBloc>().add(
                  HabitSlotToggled(habit.id, day, slot),
                ),
              ),
            ),
      ],
    );
  }
}
