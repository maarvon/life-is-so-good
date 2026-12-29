import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_style.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Today's habits on Home, each slot one tap away.
class HabitsHomeCard extends StatefulWidget {
  const HabitsHomeCard({super.key});

  @override
  State<HabitsHomeCard> createState() => _HabitsHomeCardState();
}

class _HabitsHomeCardState extends State<HabitsHomeCard> {
  final _bloc = locator<HabitsBloc>();

  @override
  void initState() {
    super.initState();
    // Home rebuilds its content on every refresh (resume, profile switch,
    // import, new day boundary), so this keeps the card on the same day.
    _bloc.add(const HabitsLoadRequested());
  }

  void _open() =>
      Navigator.of(context).pushNamed(NavigationOptions.habitsRoute);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = habitPalette(context);
    final textTheme = Theme.of(context).textTheme;
    return BlocBuilder<HabitsBloc, HabitsState>(
      bloc: _bloc,
      builder: (context, state) {
        if (state is! HabitsLoaded) return const SizedBox.shrink();
        final total = state.plannedToday;
        final done = state.doneToday;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            Dimens.spacing16,
            Dimens.spacing12,
            Dimens.spacing16,
            Dimens.spacing4,
          ),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(
              Dimens.spacing16,
              Dimens.spacing8,
              Dimens.spacing8,
              Dimens.spacing12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  identifier: 'home-habits-open',
                  child: InkWell(
                    borderRadius: Dimens.borderRadiusS,
                    onTap: _open,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.habitsTodayLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: palette.textStrong,
                              ),
                            ),
                          ),
                          const SizedBox(width: Dimens.spacing8),
                          if (total > 0)
                            Text(
                              s.habitsDoneCountLabel(done, total),
                              style: textTheme.labelLarge?.copyWith(
                                color: palette.textMuted,
                              ),
                            ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: palette.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (total > 0)
                  Padding(
                    padding: const EdgeInsets.only(
                      right: Dimens.spacing8,
                      bottom: Dimens.spacing8,
                    ),
                    child: ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: Dimens.borderRadiusS,
                        child: LinearProgressIndicator(
                          value: done / total,
                          minHeight: 8,
                          color: palette.highlight,
                          backgroundColor: palette.surfaceMuted,
                        ),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: Dimens.spacing8),
                    child: Text(
                      s.habitsEmptyLabel,
                      style: textTheme.bodyMedium?.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                for (final habit in state.habits)
                  _HabitRow(habit: habit, today: state.today),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HabitRow extends StatelessWidget {
  final HabitEntity habit;
  final DateTime today;

  const _HabitRow({required this.habit, required this.today});

  @override
  Widget build(BuildContext context) {
    final palette = habitPalette(context);
    final title = habit.title(context);
    final done = habit.doneOn(today, today);
    return Row(
      children: [
        HabitIcon(
          iconKey: habit.iconKey,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: Dimens.spacing12),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: palette.textStrong),
          ),
        ),
        for (final slot in HabitSlot.values)
          if (habit.slots.contains(slot))
            _SlotButton(
              habitId: habit.id,
              slot: slot,
              label: '$title, ${slot.label(context)}',
              done: done.contains(slot),
              today: today,
            ),
      ],
    );
  }
}

class _SlotButton extends StatelessWidget {
  final String habitId;
  final HabitSlot slot;
  final String label;
  final bool done;
  final DateTime today;

  const _SlotButton({
    required this.habitId,
    required this.slot,
    required this.label,
    required this.done,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final palette = habitPalette(context);
    return Semantics(
      identifier: 'home-habit-$habitId-${slot.name}',
      checked: done,
      child: IconButton(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: done ? palette.fill : palette.surfaceMuted,
          foregroundColor: done ? palette.onFill : palette.textMuted,
          fixedSize: const Size.square(40),
          minimumSize: const Size.square(40),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        icon: Icon(done ? Icons.check_rounded : slot.icon, size: 20),
        onPressed: () =>
            locator<HabitsBloc>().add(HabitSlotToggled(habitId, today, slot)),
      ),
    );
  }
}
