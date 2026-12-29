import 'package:equatable/equatable.dart';

/// A moment of the day a habit is done at. [anytime] is for once a day.
enum HabitSlot {
  morning,
  afternoon,
  evening,
  anytime;

  static Set<HabitSlot> parse(Iterable<String> names) => {
    for (final slot in values)
      if (names.contains(slot.name)) slot,
  };
}

/// `yyyy-MM-dd`, with ASCII digits in every locale.
String habitDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime parseHabitDay(String key) {
  final parsed = DateTime.parse(key);
  return DateTime(parsed.year, parsed.month, parsed.day);
}

class HabitDayLog extends Equatable {
  final Set<HabitSlot> done;
  final Set<HabitSlot> planned;

  const HabitDayLog({required this.done, required this.planned});

  @override
  List<Object?> get props => [done, planned];
}

class HabitEntity extends Equatable {
  final String id;

  /// Null for a suggested habit whose title follows the app language.
  final String? name;
  final String iconKey;
  final Set<HabitSlot> slots;
  final int order;
  final DateTime startDay;

  /// What was done, by [habitDayKey].
  final Map<String, HabitDayLog> logs;

  const HabitEntity({
    required this.id,
    this.name,
    required this.iconKey,
    required this.slots,
    required this.order,
    required this.startDay,
    this.logs = const {},
  });

  /// The first day that counts: a day marked before [startDay] moves it back.
  DateTime get firstDay {
    var first = habitDayKey(startDay);
    for (final key in logs.keys) {
      if (key.compareTo(first) < 0) first = key;
    }
    return parseHabitDay(first);
  }

  /// The slots shown for [day]. Today and days without a log follow the
  /// habit as it is now.
  Set<HabitSlot> slotsOn(DateTime day, DateTime today) {
    final key = habitDayKey(day);
    if (key == habitDayKey(today)) return slots;
    return logs[key]?.planned ?? slots;
  }

  Set<HabitSlot> doneOn(DateTime day, DateTime today) =>
      (logs[habitDayKey(day)]?.done ?? const <HabitSlot>{}).intersection(
        slotsOn(day, today),
      );

  /// How much of [day] was done, from 0 to 1.
  double ratioOn(DateTime day, DateTime today) {
    final planned = slotsOn(day, today);
    if (planned.isEmpty) return 0;
    return doneOn(day, today).length / planned.length;
  }

  /// The share of the last [days] days that was done, from 0 to 1, or null
  /// while there is no day to count.
  ///
  /// A missed day lowers the figure a little instead of resetting it. Days
  /// before [firstDay] do not count, and today only counts once it is
  /// complete: at noon the evening is not missed, it has not come yet.
  double? consistency(int days, DateTime today) {
    final first = firstDay;
    var total = 0.0;
    var counted = 0;
    for (var i = 0; i < days; i++) {
      final day = DateTime(today.year, today.month, today.day - i);
      if (day.isBefore(first)) break;
      final ratio = ratioOn(day, today);
      if (i == 0 && ratio < 1) continue;
      total += ratio;
      counted++;
    }
    return counted == 0 ? null : total / counted;
  }

  @override
  List<Object?> get props => [id, name, iconKey, slots, order, startDay, logs];
}
