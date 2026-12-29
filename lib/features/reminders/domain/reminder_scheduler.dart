import 'dart:io';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/widgets.dart' show basicLocaleListResolution;
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/l10n/app_locales.dart';
import 'package:opennutritracker/core/utils/daily_reminder_scheduler.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/features/reminders/data/repository/reminder_repository.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Makes the notifications the OS holds match the saved reminders of the
/// active profile.
///
/// The OS keeps the text, picture and times it was handed, so [sync] runs
/// after anything that changes them: an edit, a start-up, a language change, a
/// profile switch or a restored backup. One runs at a time, and each reads
/// the saved state only once it is its turn.
class ReminderScheduler {
  ReminderScheduler(
    this._repository,
    this._configRepository,
    this._dailyReminder,
    this._notifications,
  );

  final ReminderRepository _repository;
  final ConfigRepository _configRepository;
  final DailyReminderScheduler _dailyReminder;
  final NotificationService _notifications;
  final _log = Logger('ReminderScheduler');

  Locale? _locale;
  Future<void> _last = Future.value();

  /// Follows a new app language; null is the one of the device.
  Future<void> setLocale(Locale? locale) {
    _locale = locale;
    return refresh();
  }

  /// [sync] for callers that must not fail on it.
  Future<void> refresh() async {
    try {
      await sync();
    } catch (error, stackTrace) {
      _log.warning('Could not refresh the reminders', error, stackTrace);
    }
  }

  /// Rethrows the first failure, after trying every reminder.
  Future<void> sync() {
    final run = _last.then((_) => _sync());
    _last = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _sync() async {
    final locale = basicLocaleListResolution(
      _locale != null ? [_locale!] : PlatformDispatcher.instance.locales,
      appLocales(S.supportedLocales),
    );
    final s = lookupS(locale);
    await _adoptDailyReminder(locale);

    final wanted = <int, (ReminderEntity, int)>{};
    for (final reminder in _repository.getAll()) {
      if (!reminder.enabled) continue;
      for (final time in reminder.times) {
        var id = notificationId(reminder.id, time);
        while (wanted.containsKey(id)) {
          id++;
        }
        wanted[id] = (reminder, time);
      }
    }

    for (final id in await _notifications.pendingReminderIds()) {
      if (!wanted.containsKey(id)) await _notifications.cancelReminder(id);
    }

    (Object, StackTrace)? failure;
    for (final MapEntry(key: id, value: (reminder, time)) in wanted.entries) {
      try {
        await _notifications.scheduleReminder(
          id: id,
          hour: time ~/ 60,
          minute: time % 60,
          title: reminder.shownTitle(s),
          body: reminder.shownMessage(s),
          imagePath: await _existingImage(reminder.imagePath),
          channelName: s.remindersLabel,
          channelDescription: s.remindersChannelDescription,
        );
      } catch (error, stackTrace) {
        _log.warning('Could not schedule a reminder', error, stackTrace);
        failure ??= (error, stackTrace);
      }
    }
    if (failure case (final error, final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Turns the single meal reminder of earlier versions, which onboarding
  /// still offers, into one of the editable ones.
  Future<void> _adoptDailyReminder(Locale locale) async {
    final config = await _configRepository.getConfig();
    if (!config.notificationsEnabled) return;
    final existing = _repository.get(ReminderEntity.mealsId);
    await _repository.save(
      ReminderEntity(
        id: ReminderEntity.mealsId,
        title: existing?.title,
        message: existing?.message,
        imagePath: existing?.imagePath,
        times:
            existing?.times ??
            [config.notificationHour * 60 + config.notificationMinute],
      ),
    );
    await _dailyReminder.setEnabled(false, locale: locale);
  }

  Future<String?> _existingImage(String? relative) async {
    final sanitized = relative == null
        ? null
        : UserImageStorage.sanitizeRelative(relative);
    if (sanitized == null) return null;
    final path = await UserImageStorage.absolutePath(sanitized);
    return await File(path).exists() ? path : null;
  }

  /// The same number on every run for the same reminder and time (FNV-1a;
  /// `String.hashCode` makes no such promise), within a positive 32-bit int.
  static int notificationId(String reminderId, int time) {
    var hash = 0x811c9dc5;
    for (final unit in '$reminderId|$time'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return NotificationService.firstReminderId + (hash & 0x3fffffff);
  }
}
