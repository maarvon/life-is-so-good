import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:json_annotation/json_annotation.dart';

part 'habit_log_dbo.g.dart';

/// What was done of one habit on one logical day. A day with nothing done has
/// no row.
@HiveType(typeId: 25)
@JsonSerializable()
class HabitLogDBO extends HiveObject {
  @HiveField(0)
  String habitId;

  /// `yyyy-MM-dd` of the logical day, not a clock reading.
  @HiveField(1)
  String day;
  @HiveField(2)
  List<String> doneSlots;

  /// The slots the habit had that day, so editing it later does not rewrite
  /// how past days turned out.
  @HiveField(3)
  List<String> plannedSlots;

  HabitLogDBO({
    required this.habitId,
    required this.day,
    required this.doneSlots,
    required this.plannedSlots,
  });

  String get storageKey => keyOf(habitId, day);

  static String keyOf(String habitId, String day) => '$habitId|$day';

  factory HabitLogDBO.fromJson(Map<String, dynamic> json) =>
      _$HabitLogDBOFromJson(json);

  Map<String, dynamic> toJson() => _$HabitLogDBOToJson(this);
}
