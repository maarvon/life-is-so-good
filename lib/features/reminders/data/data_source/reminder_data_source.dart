import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';

class ReminderDataSource {
  final HiveDBProvider _db;

  ReminderDataSource(this._db);

  Box<ReminderDBO> get _box => _db.reminderBox;

  List<ReminderDBO> all() => _box.values.toList();

  ReminderDBO? get(String id) => _box.get(id);

  Future<void> putAll(Iterable<ReminderDBO> reminders) =>
      _box.putAll({for (final reminder in reminders) reminder.id: reminder});

  Future<void> delete(String id) => _box.delete(id);
}
