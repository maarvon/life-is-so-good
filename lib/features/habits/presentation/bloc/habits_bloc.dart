import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/utils/calc/day_boundary_calc.dart';
import 'package:opennutritracker/features/habits/data/repository/habit_repository.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:uuid/uuid.dart';

sealed class HabitsEvent extends Equatable {
  const HabitsEvent();

  @override
  List<Object?> get props => [];
}

class HabitsLoadRequested extends HabitsEvent {
  const HabitsLoadRequested();
}

class HabitSlotToggled extends HabitsEvent {
  final String habitId;
  final DateTime day;
  final HabitSlot slot;

  const HabitSlotToggled(this.habitId, this.day, this.slot);

  @override
  List<Object?> get props => [habitId, day, slot];
}

/// Creates a habit, or changes [existing].
class HabitSaved extends HabitsEvent {
  final HabitEntity? existing;
  final String? name;
  final String iconKey;
  final Set<HabitSlot> slots;

  const HabitSaved({
    this.existing,
    required this.name,
    required this.iconKey,
    required this.slots,
  });

  @override
  List<Object?> get props => [existing, name, iconKey, slots];
}

class HabitDeleted extends HabitsEvent {
  final String habitId;

  const HabitDeleted(this.habitId);

  @override
  List<Object?> get props => [habitId];
}

sealed class HabitsState extends Equatable {
  const HabitsState();

  @override
  List<Object?> get props => [];
}

class HabitsInitial extends HabitsState {
  const HabitsInitial();
}

class HabitsLoaded extends HabitsState {
  final List<HabitEntity> habits;

  /// The logical today, by the day boundary the user set.
  final DateTime today;

  const HabitsLoaded({required this.habits, required this.today});

  HabitEntity? habit(String id) {
    for (final habit in habits) {
      if (habit.id == id) return habit;
    }
    return null;
  }

  int get plannedToday =>
      habits.fold(0, (sum, habit) => sum + habit.slots.length);

  int get doneToday =>
      habits.fold(0, (sum, habit) => sum + habit.doneOn(today, today).length);

  @override
  List<Object?> get props => [habits, today];
}

class HabitsBloc extends Bloc<HabitsEvent, HabitsState> {
  final HabitRepository _repository;
  final GetConfigUsecase _getConfig;

  HabitsBloc(this._repository, this._getConfig) : super(const HabitsInitial()) {
    // One at a time, so a load never lands on top of a newer change.
    on<HabitsEvent>(_onEvent, transformer: sequential());
  }

  Future<void> _onEvent(HabitsEvent event, Emitter<HabitsState> emit) async {
    final config = await _getConfig.getConfig();
    final today = DayBoundaryCalc.currentLogicalDayMinutes(
      config.dayStartOffsetTotalMinutes,
    );
    switch (event) {
      case HabitsLoadRequested():
        break;
      case HabitSlotToggled(:final habitId, :final day, :final slot):
        await _repository.toggleSlot(
          habitId: habitId,
          day: day,
          slot: slot,
          today: today,
        );
      case HabitSaved(:final existing):
        await _repository.saveHabit(
          HabitEntity(
            id: existing?.id ?? const Uuid().v4(),
            name: event.name,
            iconKey: event.iconKey,
            slots: event.slots,
            order: existing?.order ?? _repository.nextOrder(),
            startDay: existing?.startDay ?? today,
          ),
        );
      case HabitDeleted(:final habitId):
        await _repository.deleteHabit(habitId);
    }
    emit(
      HabitsLoaded(habits: await _repository.loadHabits(today), today: today),
    );
  }
}
