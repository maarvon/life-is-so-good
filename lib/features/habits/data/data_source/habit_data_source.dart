import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:opennutritracker/core/data/dbo/habit_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_log_dbo.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';

class HabitDataSource {
  final HiveDBProvider _db;

  HabitDataSource(this._db);

  Box<HabitDBO> get _habits => _db.habitBox;
  Box<HabitLogDBO> get _logs => _db.habitLogBox;

  List<HabitDBO> allHabits() => _habits.values.toList();

  HabitDBO? getHabit(String id) => _habits.get(id);

  Future<void> putHabits(Iterable<HabitDBO> habits) =>
      _habits.putAll({for (final habit in habits) habit.id: habit});

  Future<void> deleteHabit(String id) => _habits.delete(id);

  List<HabitLogDBO> allLogs() => _logs.values.toList();

  HabitLogDBO? getLog(String habitId, String day) =>
      _logs.get(HabitLogDBO.keyOf(habitId, day));

  Future<void> putLogs(Iterable<HabitLogDBO> logs) =>
      _logs.putAll({for (final log in logs) log.storageKey: log});

  Future<void> deleteLog(String habitId, String day) =>
      _logs.delete(HabitLogDBO.keyOf(habitId, day));

  Future<void> deleteLogsOf(String habitId) => _logs.deleteAll([
    for (final log in allLogs())
      if (log.habitId == habitId) log.storageKey,
  ]);
}
