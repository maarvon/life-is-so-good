import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/features/reminders/data/repository/reminder_repository.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/reminders/domain/reminder_scheduler.dart';

sealed class RemindersEvent extends Equatable {
  const RemindersEvent();

  @override
  List<Object?> get props => [];
}

class RemindersLoadRequested extends RemindersEvent {
  const RemindersLoadRequested();
}

class ReminderSaved extends RemindersEvent {
  final ReminderEntity reminder;

  const ReminderSaved(this.reminder);

  @override
  List<Object?> get props => [reminder];
}

class ReminderDeleted extends RemindersEvent {
  final String id;

  const ReminderDeleted(this.id);

  @override
  List<Object?> get props => [id];
}

class RemindersState extends Equatable {
  /// Null while loading.
  final List<ReminderEntity>? reminders;

  /// Whether Android lets the app show notifications.
  final bool allowed;
  final bool scheduleFailed;

  const RemindersState({
    this.reminders,
    this.allowed = true,
    this.scheduleFailed = false,
  });

  @override
  List<Object?> get props => [reminders, allowed, scheduleFailed];
}

class RemindersBloc extends Bloc<RemindersEvent, RemindersState> {
  final ReminderRepository _repository;
  final ReminderScheduler _scheduler;
  final NotificationService _notifications;
  final _log = Logger('RemindersBloc');

  RemindersBloc(this._repository, this._scheduler, this._notifications)
    : super(const RemindersState()) {
    on<RemindersEvent>(_onEvent, transformer: sequential());
  }

  Future<void> _onEvent(
    RemindersEvent event,
    Emitter<RemindersState> emit,
  ) async {
    String? replacedImage;
    switch (event) {
      case RemindersLoadRequested():
        break;
      case ReminderSaved(:final reminder):
        final before = _repository.get(reminder.id)?.imagePath;
        if (before != reminder.imagePath) replacedImage = before;
        await _repository.save(reminder);
      case ReminderDeleted(:final id):
        replacedImage = _repository.get(id)?.imagePath;
        await _repository.delete(id);
    }

    var failed = false;
    var allowed = true;
    try {
      await _scheduler.sync();
    } catch (error, stackTrace) {
      _log.warning('Could not schedule the reminders', error, stackTrace);
      failed = true;
    }
    try {
      allowed = await _notifications.areNotificationsAllowed();
    } catch (error, stackTrace) {
      _log.warning('Could not read the permission', error, stackTrace);
    }
    // Only now: until the sync, a pending notification still pointed at it.
    if (replacedImage != null) await UserImageStorage.delete(replacedImage);

    emit(
      RemindersState(
        reminders: _repository.getAll(),
        allowed: allowed,
        scheduleFailed: failed,
      ),
    );
  }
}
