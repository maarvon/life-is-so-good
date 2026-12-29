import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:json_annotation/json_annotation.dart';

part 'habit_dbo.g.dart';

/// One habit the user keeps an eye on. Suggested habits have a fixed [id] and
/// no [name], so their title follows the app language until it is edited.
@HiveType(typeId: 24)
@JsonSerializable()
class HabitDBO extends HiveObject {
  @HiveField(0)
  String id;
  @HiveField(1)
  String? name;
  @HiveField(2)
  String iconKey;

  /// Names of `HabitSlot` values, in the order of the day.
  @HiveField(3)
  List<String> slots;
  @HiveField(4)
  int order;

  /// `yyyy-MM-dd`. Days before it never count against the habit.
  @HiveField(5)
  String startDay;

  /// A removed suggested habit. The row stays so it is not suggested again.
  @HiveField(6)
  bool removed;

  HabitDBO({
    required this.id,
    this.name,
    required this.iconKey,
    required this.slots,
    required this.order,
    required this.startDay,
    this.removed = false,
  });

  factory HabitDBO.fromJson(Map<String, dynamic> json) =>
      _$HabitDBOFromJson(json);

  Map<String, dynamic> toJson() => _$HabitDBOToJson(this);
}
