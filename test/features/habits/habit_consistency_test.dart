import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';

const _two = {HabitSlot.morning, HabitSlot.evening};
final _today = DateTime(2026, 3, 10);

HabitEntity _habit(
  Map<String, HabitDayLog> logs, {
  DateTime? start,
  Set<HabitSlot> slots = _two,
}) => HabitEntity(
  id: 'h',
  iconKey: 'heart',
  slots: slots,
  order: 0,
  startDay: start ?? DateTime(2026, 1, 1),
  logs: logs,
);

const _full = HabitDayLog(done: _two, planned: _two);
const _half = HabitDayLog(done: {HabitSlot.morning}, planned: _two);

void main() {
  test('a missed day lowers the share instead of resetting it', () {
    final habit = _habit({
      for (final d in ['04', '05', '06', '08', '09']) '2026-03-$d': _full,
      '2026-03-10': _full,
    });
    // The 7th is the only miss in the seven days ending on the 10th.
    expect(habit.consistency(7, _today), closeTo(6 / 7, 1e-9));
  });

  test('part of a day counts as that part', () {
    final habit = _habit({'2026-03-09': _half}, start: DateTime(2026, 3, 9));
    expect(habit.consistency(7, _today), 0.5);
  });

  test('an unfinished today is not held against the habit', () {
    final logs = {'2026-03-09': _full, '2026-03-10': _half};
    final habit = _habit(logs, start: DateTime(2026, 3, 9));
    expect(habit.consistency(7, _today), 1);
  });

  test('days before the habit began do not count', () {
    expect(_habit(const {}, start: _today).consistency(30, _today), isNull);
    final habit = _habit({'2026-03-08': _full}, start: DateTime(2026, 3, 8));
    expect(habit.consistency(30, _today), 0.5);
  });

  test('marking a day before the start moves the start back', () {
    final habit = _habit({'2026-03-08': _full}, start: _today);
    expect(habit.firstDay, DateTime(2026, 3, 8));
    expect(habit.consistency(30, _today), 0.5);
  });

  test('adding a time of day does not rewrite past days', () {
    final habit = _habit(
      {'2026-03-09': _full},
      start: DateTime(2026, 3, 9),
      slots: {..._two, HabitSlot.afternoon},
    );
    expect(habit.ratioOn(DateTime(2026, 3, 9), _today), 1);
    expect(habit.slotsOn(_today, _today), hasLength(3));
  });
}
