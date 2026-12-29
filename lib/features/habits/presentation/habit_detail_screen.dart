import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/habits_screen.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_edit_sheet.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_slot_chips.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habit_style.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:table_calendar/table_calendar.dart';

/// Consistency and calendar of one habit. Past days can be corrected.
class HabitDetailScreen extends StatefulWidget {
  final String habitId;

  const HabitDetailScreen({super.key, required this.habitId});

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  final _bloc = locator<HabitsBloc>();

  /// Null follows today.
  DateTime? _selected;
  DateTime? _focused;

  Future<void> _confirmDelete() async {
    final s = S.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.habitDeleteLabel),
        content: Text(s.habitDeleteContent),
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
    if (confirmed != true || !mounted) return;
    _bloc.add(HabitDeleted(widget.habitId));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return BlocBuilder<HabitsBloc, HabitsState>(
      bloc: _bloc,
      builder: (context, state) {
        final habit = state is HabitsLoaded
            ? state.habit(widget.habitId)
            : null;
        if (state is! HabitsLoaded || habit == null) {
          return Scaffold(appBar: AppBar());
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(
              habit.title(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              Semantics(
                identifier: 'habit-detail-edit',
                child: IconButton(
                  tooltip: s.habitEditLabel,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showHabitEditSheet(context, habit),
                ),
              ),
              Semantics(
                identifier: 'habit-detail-delete',
                child: IconButton(
                  tooltip: s.habitDeleteLabel,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _confirmDelete,
                ),
              ),
            ],
          ),
          body: _content(context, habit, state.today),
        );
      },
    );
  }

  Widget _content(BuildContext context, HabitEntity habit, DateTime today) {
    final s = S.of(context);
    final palette = habitPalette(context);
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: palette.textMuted);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final selected = _selected ?? today;
    return ListView(
      padding: const EdgeInsets.all(Dimens.spacing16),
      children: [
        Row(
          children: [
            Expanded(
              child: _ConsistencyTile(
                label: s.habitConsistencySevenDays,
                ratio: habit.consistency(7, today),
              ),
            ),
            const SizedBox(width: Dimens.spacing12),
            Expanded(
              child: _ConsistencyTile(
                label: s.habitConsistencyThirtyDays,
                ratio: habit.consistency(30, today),
              ),
            ),
          ],
        ),
        const SizedBox(height: Dimens.spacing8),
        Text(s.habitConsistencyHint, style: muted),
        const SizedBox(height: Dimens.spacing16),
        AppCard(
          padding: const EdgeInsets.all(Dimens.spacing8),
          child: Semantics(
            identifier: 'habit-detail-calendar',
            child: _calendar(context, habit, today, selected, palette, locale),
          ),
        ),
        const SizedBox(height: Dimens.spacing8),
        Text(s.habitsDayTapHint, style: muted),
        const SizedBox(height: Dimens.spacing16),
        AppCard(
          padding: const EdgeInsets.all(Dimens.spacing16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                toBeginningOfSentenceCase(
                  DateFormat.MMMMEEEEd(locale).format(selected),
                ),
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.textStrong,
                ),
              ),
              const SizedBox(height: Dimens.spacing4),
              HabitSlotChips(habit: habit, day: selected, today: today),
            ],
          ),
        ),
      ],
    );
  }

  Widget _calendar(
    BuildContext context,
    HabitEntity habit,
    DateTime today,
    DateTime selected,
    AppPalette palette,
    String locale,
  ) {
    final s = S.of(context);
    final textTheme = Theme.of(context).textTheme;
    final weekday = (textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: palette.textMuted,
    );
    Widget cell(BuildContext context, DateTime day, DateTime _) => _DayCell(
      day: day,
      ratio: habit.ratioOn(day, today),
      selected: isSameDay(day, selected),
      isToday: isSameDay(day, today),
      enabled: !day.isAfter(DateTime.utc(today.year, today.month, today.day)),
    );
    return TableCalendar<void>(
      locale: locale,
      firstDay: DateTime(today.year - 2, today.month, today.day),
      lastDay: today,
      focusedDay: _focused ?? selected,
      currentDay: today,
      startingDayOfWeek: StartingDayOfWeek.monday,
      availableGestures: AvailableGestures.horizontalSwipe,
      headerStyle: HeaderStyle(
        titleCentered: true,
        formatButtonVisible: false,
        titleTextStyle: (textTheme.titleMedium ?? const TextStyle()).copyWith(
          fontWeight: FontWeight.w700,
          color: palette.textStrong,
        ),
        leftChevronIcon: Icon(
          Icons.chevron_left_rounded,
          color: palette.textMuted,
          semanticLabel: s.calendarPreviousMonthLabel,
        ),
        rightChevronIcon: Icon(
          Icons.chevron_right_rounded,
          color: palette.textMuted,
          semanticLabel: s.calendarNextMonthLabel,
        ),
      ),
      daysOfWeekHeight: MediaQuery.textScalerOf(context).scale(20),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: weekday,
        weekendStyle: weekday,
      ),
      calendarStyle: const CalendarStyle(outsideDaysVisible: false),
      calendarBuilders: CalendarBuilders(
        defaultBuilder: cell,
        todayBuilder: cell,
        disabledBuilder: cell,
      ),
      onPageChanged: (day) => _focused = day,
      onDaySelected: (day, focused) => setState(() {
        _selected = isSameDay(day, today)
            ? null
            : DateTime(day.year, day.month, day.day);
        _focused = focused;
      }),
    );
  }
}

class _ConsistencyTile extends StatelessWidget {
  final String label;
  final double? ratio;

  const _ConsistencyTile({required this.label, required this.ratio});

  @override
  Widget build(BuildContext context) {
    final palette = habitPalette(context);
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(Dimens.spacing16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            habitPercent(context, ratio),
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}

/// A day filled from the bottom by how much was done, with a gold ring once
/// it is complete. An empty day stays plain: it is not marked as a failure.
class _DayCell extends StatelessWidget {
  final DateTime day;
  final double ratio;
  final bool selected;
  final bool isToday;
  final bool enabled;

  const _DayCell({
    required this.day,
    required this.ratio,
    required this.selected,
    required this.isToday,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final palette = habitPalette(context);
    final accent = Theme.of(context).colorScheme.primary;
    final complete = ratio >= 1;
    // Lighter while partial, so the number reads across both halves.
    final partialAlpha = palette.brightness == Brightness.dark ? 0.4 : 0.8;
    final fill = complete
        ? palette.fill
        : palette.fill.withValues(alpha: partialAlpha);
    return Semantics(
      label: habitPercent(context, ratio),
      selected: selected,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 2,
              color: selected
                  ? accent
                  : complete
                  ? palette.highlight
                  : Colors.transparent,
            ),
            gradient: ratio == 0
                ? null
                : LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      fill,
                      fill,
                      palette.surfaceMuted,
                      palette.surfaceMuted,
                    ],
                    stops: [0, ratio, ratio, 1],
                  ),
          ),
          child: Text(
            '${day.day}',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.4),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: isToday ? FontWeight.w800 : null,
              color: complete
                  ? palette.onFill
                  : isToday
                  ? accent
                  : enabled
                  ? palette.textStrong
                  : palette.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
