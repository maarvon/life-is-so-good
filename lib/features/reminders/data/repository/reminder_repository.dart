import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/features/reminders/data/data_source/reminder_data_source.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';

class ReminderRepository {
  final ReminderDataSource _dataSource;

  ReminderRepository(this._dataSource);

  /// Every reminder, by its first time of the day.
  List<ReminderEntity> getAll() =>
      _dataSource.all().map(ReminderEntity.fromDBO).toList()..sort((a, b) {
        final byTime = _first(a).compareTo(_first(b));
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });

  ReminderEntity? get(String id) {
    final dbo = _dataSource.get(id);
    return dbo == null ? null : ReminderEntity.fromDBO(dbo);
  }

  Future<void> save(ReminderEntity reminder) =>
      _dataSource.putAll([reminder.toDBO()]);

  Future<void> delete(String id) => _dataSource.delete(id);

  List<ReminderDBO> getAllDBOs() => _dataSource.all();

  Future<void> addAllDBOs(List<ReminderDBO> reminders) =>
      _dataSource.putAll(reminders);

  static int _first(ReminderEntity reminder) =>
      reminder.times.firstOrNull ?? ReminderEntity.minutesPerDay;
}
