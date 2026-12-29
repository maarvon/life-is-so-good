import 'package:equatable/equatable.dart';
import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/generated/l10n.dart';

class ReminderEntity extends Equatable {
  /// The meal reminder the app used to have as a single switch.
  static const mealsId = 'daily-meals';

  static const minutesPerDay = 24 * 60;

  final String id;
  final String? title;
  final String? message;

  /// Minutes since midnight, ascending and without repeats.
  final List<int> times;
  final String? imagePath;
  final bool enabled;

  const ReminderEntity({
    required this.id,
    this.title,
    this.message,
    required this.times,
    this.imagePath,
    this.enabled = true,
  });

  factory ReminderEntity.fromDBO(ReminderDBO dbo) => ReminderEntity(
    id: dbo.id,
    title: dbo.title,
    message: dbo.message,
    times: normalizeTimes(dbo.times),
    imagePath: dbo.imagePath,
    enabled: dbo.enabled,
  );

  ReminderDBO toDBO() => ReminderDBO(
    id: id,
    title: title,
    message: message,
    times: times,
    imagePath: imagePath,
    enabled: enabled,
  );

  static List<int> normalizeTimes(Iterable<int> times) => {
    for (final time in times)
      if (time >= 0 && time < minutesPerDay) time,
  }.toList()..sort();

  bool get _usesAppText => title == null && message == null;

  String shownTitle(S s) =>
      _usesAppText ? s.notificationsDailyReminderTitle : title ?? s.appTitle;

  String shownMessage(S s) =>
      _usesAppText ? s.notificationsDailyReminderBody : message ?? '';

  ReminderEntity withEnabled(bool enabled) => ReminderEntity(
    id: id,
    title: title,
    message: message,
    times: times,
    imagePath: imagePath,
    enabled: enabled,
  );

  @override
  List<Object?> get props => [id, title, message, times, imagePath, enabled];
}
