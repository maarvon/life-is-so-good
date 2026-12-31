import 'package:flutter/foundation.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/utils/calc/day_boundary_calc.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';

/// The steps the user wrote down, one total per diary day.
///
/// They are kept apart from the logged activities, and so out of the calorie
/// goal: the activity level the goal starts from already counts everyday
/// walking.
class StepsRepository extends ChangeNotifier {
  /// Above any day on foot, and still short enough for a card.
  static const maxSteps = 200000;

  static final _dayKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final HiveDBProvider _db;
  final ConfigRepository _config;

  /// Notifies when a total changes, and when another profile's data opens.
  StepsRepository(this._db, this._config) {
    _db.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _db.removeListener(notifyListeners);
    super.dispose();
  }

  /// [day] is either a moment or the label of a diary day.
  Future<int?> stepsOn(DateTime day) async {
    final key = await _keyOf(day);
    return _db.stepsBox.get(key);
  }

  /// Replaces the total of [day]. Null or zero removes it.
  Future<void> setSteps(DateTime day, int? steps) async {
    final key = await _keyOf(day);
    if (steps == null || steps <= 0) {
      await _db.stepsBox.delete(key);
    } else {
      await _db.stepsBox.put(key, steps.clamp(1, maxSteps));
    }
    notifyListeners();
  }

  Future<String> _keyOf(DateTime day) async => DayBoundaryCalc.dayKeyOf(
    day,
    (await _config.getConfig()).dayStartOffsetTotalMinutes,
  );

  List<Map<String, dynamic>> toBackup() => [
    for (final MapEntry(:key, :value) in _db.stepsBox.toMap().entries)
      {'day': key, 'steps': value},
  ];

  /// A row of [toBackup]. Throws on one that no version of the app writes.
  static MapEntry<String, int> fromBackup(Map<String, dynamic> json) {
    final day = json['day'] as String;
    final steps = json['steps'] as int;
    if (!_dayKey.hasMatch(day) || steps < 1 || steps > maxSteps) {
      throw FormatException('Not a day of steps', json);
    }
    return MapEntry(day, steps);
  }

  Future<void> restore(Iterable<MapEntry<String, int>> days) async {
    await _db.stepsBox.putAll(Map.fromEntries(days));
    notifyListeners();
  }
}
