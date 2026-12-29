import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:json_annotation/json_annotation.dart';

part 'reminder_dbo.g.dart';

/// A daily reminder with its own text, picture and times.
@HiveType(typeId: 26)
@JsonSerializable()
class ReminderDBO extends HiveObject {
  @HiveField(0)
  String id;

  /// With [message] also null, the app's own text in the app language.
  @HiveField(1)
  String? title;
  @HiveField(2)
  String? message;

  /// Minutes since midnight, ascending.
  @HiveField(3)
  List<int> times;

  /// Relative slug, see `UserImageStorage`.
  @HiveField(4)
  String? imagePath;
  @HiveField(5)
  bool enabled;

  ReminderDBO({
    required this.id,
    this.title,
    this.message,
    required this.times,
    this.imagePath,
    required this.enabled,
  });

  factory ReminderDBO.fromJson(Map<String, dynamic> json) =>
      _$ReminderDBOFromJson(json);

  Map<String, dynamic> toJson() => _$ReminderDBOToJson(this);
}
