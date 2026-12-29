import 'package:opennutritracker/core/data/dbo/habit_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_log_dbo.dart';
import 'package:opennutritracker/features/habits/data/data_source/habit_data_source.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/habits/domain/entity/suggested_habits.dart';

class HabitRepository {
  final HabitDataSource _dataSource;

  HabitRepository(this._dataSource);

  /// The habits with their history, in display order. Adds the suggested
  /// habits this profile has never had, starting [today].
  Future<List<HabitEntity>> loadHabits(DateTime today) async {
    await _addMissingSuggestions(today);

    final logs = <String, Map<String, HabitDayLog>>{};
    for (final log in _dataSource.allLogs()) {
      (logs[log.habitId] ??= {})[log.day] = HabitDayLog(
        done: HabitSlot.parse(log.doneSlots),
        planned: HabitSlot.parse(log.plannedSlots),
      );
    }
    return [
      for (final dbo in _dataSource.allHabits())
        if (!dbo.removed)
          HabitEntity(
            id: dbo.id,
            name: dbo.name,
            iconKey: dbo.iconKey,
            slots: HabitSlot.parse(dbo.slots),
            order: dbo.order,
            startDay: parseHabitDay(dbo.startDay),
            logs: logs[dbo.id] ?? const {},
          ),
    ]..sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
  }

  Future<void> _addMissingSuggestions(DateTime today) async {
    final missing = [
      for (final (index, habit) in suggestedHabits.indexed)
        if (_dataSource.getHabit(habit.id) == null)
          HabitDBO(
            id: habit.id,
            iconKey: habit.iconKey,
            slots: [for (final slot in habit.slots) slot.name],
            order: index,
            startDay: habitDayKey(today),
          ),
    ];
    if (missing.isNotEmpty) await _dataSource.putHabits(missing);
  }

  int nextOrder() => _dataSource.allHabits().fold(
    suggestedHabits.length,
    (next, habit) => habit.order >= next ? habit.order + 1 : next,
  );

  Future<void> saveHabit(HabitEntity habit) => _dataSource.putHabits([
    HabitDBO(
      id: habit.id,
      name: habit.name,
      iconKey: habit.iconKey,
      slots: _names(habit.slots),
      order: habit.order,
      startDay: habitDayKey(habit.startDay),
    ),
  ]);

  /// Removes a habit and its history. A suggested one leaves an empty row
  /// behind, so [loadHabits] does not bring it back.
  Future<void> deleteHabit(String id) async {
    final habit = _dataSource.getHabit(id);
    await _dataSource.deleteLogsOf(id);
    if (habit != null && suggestedHabits.any((s) => s.id == id)) {
      await _dataSource.putHabits([
        HabitDBO(
          id: id,
          iconKey: habit.iconKey,
          slots: habit.slots,
          order: habit.order,
          startDay: habit.startDay,
          removed: true,
        ),
      ]);
    } else {
      await _dataSource.deleteHabit(id);
    }
  }

  /// Marks or unmarks one [slot] of [day]. Reads the stored habit rather than
  /// a copy held by a screen, so two quick taps never undo each other.
  Future<void> toggleSlot({
    required String habitId,
    required DateTime day,
    required HabitSlot slot,
    required DateTime today,
  }) async {
    final habit = _dataSource.getHabit(habitId);
    if (habit == null || habit.removed) return;
    final key = habitDayKey(day);
    final log = _dataSource.getLog(habitId, key);
    final planned = HabitSlot.parse(
      log == null || key == habitDayKey(today) ? habit.slots : log.plannedSlots,
    );
    if (!planned.contains(slot)) return;

    final done = HabitSlot.parse(log?.doneSlots ?? const <String>[]);
    if (!done.remove(slot)) done.add(slot);
    final kept = done.intersection(planned);
    if (kept.isEmpty) {
      await _dataSource.deleteLog(habitId, key);
    } else {
      await _dataSource.putLogs([
        HabitLogDBO(
          habitId: habitId,
          day: key,
          doneSlots: _names(kept),
          plannedSlots: _names(planned),
        ),
      ]);
    }
  }

  List<HabitDBO> getAllHabitDBOs() => _dataSource.allHabits();

  List<HabitLogDBO> getAllLogDBOs() => _dataSource.allLogs();

  /// Restores a backup: habits replace by id and logs by habit and day. A
  /// habit the backup had removed stays when it has history on this device.
  Future<void> addAll(List<HabitDBO> habits, List<HabitLogDBO> logs) async {
    final withHistory = {for (final log in _dataSource.allLogs()) log.habitId};
    await _dataSource.putHabits([
      for (final habit in habits)
        if (!habit.removed || !withHistory.contains(habit.id)) habit,
    ]);
    await _dataSource.putLogs(logs);
  }

  static List<String> _names(Set<HabitSlot> slots) => [
    for (final slot in HabitSlot.values)
      if (slots.contains(slot)) slot.name,
  ];
}
