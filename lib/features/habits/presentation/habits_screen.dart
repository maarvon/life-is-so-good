import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/habit_detail_screen.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_edit_sheet.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_slot_chips.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_style.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// "80%", or a dash while there is no day to count.
String habitPercent(BuildContext context, double? ratio) => ratio == null
    ? '–'
    : NumberFormat.percentPattern(
        Localizations.localeOf(context).toLanguageTag(),
      ).format(ratio);

class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key});

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  final _bloc = locator<HabitsBloc>();

  @override
  void initState() {
    super.initState();
    _bloc.add(const HabitsLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.habitsLabel),
        actions: [
          Semantics(
            identifier: 'habits-reminders',
            child: IconButton(
              tooltip: s.remindersLabel,
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => Navigator.of(
                context,
              ).pushNamed(NavigationOptions.remindersRoute),
            ),
          ),
        ],
      ),
      floatingActionButton: Semantics(
        identifier: 'habits-add',
        child: FloatingActionButton.extended(
          onPressed: () => showHabitEditSheet(context),
          icon: const Icon(Icons.add),
          label: Text(s.habitAddLabel),
        ),
      ),
      body: BlocBuilder<HabitsBloc, HabitsState>(
        bloc: _bloc,
        builder: (context, state) => switch (state) {
          HabitsInitial() => const Center(child: CircularProgressIndicator()),
          HabitsLoaded(habits: []) => Center(child: Text(s.habitsEmptyLabel)),
          HabitsLoaded(:final habits, :final today) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              Dimens.spacing16,
              Dimens.spacing8,
              Dimens.spacing16,
              96,
            ),
            itemCount: habits.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: Dimens.spacing12),
            itemBuilder: (context, index) =>
                _HabitCard(habit: habits[index], today: today),
          ),
        },
      ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  final HabitEntity habit;
  final DateTime today;

  const _HabitCard({required this.habit, required this.today});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = habitPalette(context);
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: palette.textMuted);
    final week = habitPercent(context, habit.consistency(7, today));
    final month = habitPercent(context, habit.consistency(30, today));
    return AppCard(
      child: Semantics(
        identifier: 'habits-open-${habit.id}',
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => HabitDetailScreen(habitId: habit.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Dimens.spacing16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HabitIcon(
                      iconKey: habit.iconKey,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: Dimens.spacing12),
                    Expanded(
                      child: Text(
                        habit.title(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: palette.textMuted),
                  ],
                ),
                const SizedBox(height: Dimens.spacing4),
                HabitSlotChips(habit: habit, day: today, today: today),
                const SizedBox(height: Dimens.spacing4),
                Wrap(
                  spacing: Dimens.spacing16,
                  children: [
                    Text('${s.habitConsistencySevenDays}: $week', style: muted),
                    Text(
                      '${s.habitConsistencyThirtyDays}: $month',
                      style: muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
