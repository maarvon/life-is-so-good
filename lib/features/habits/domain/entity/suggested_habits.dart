import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';

class SuggestedHabit {
  final String id;
  final String iconKey;
  final Set<HabitSlot> slots;

  const SuggestedHabit(this.id, this.iconKey, this.slots);
}

/// The habits a profile starts with. Ids are stored: never rename one.
const suggestedHabits = [
  SuggestedHabit('brush-teeth', 'tooth', {
    HabitSlot.morning,
    HabitSlot.afternoon,
    HabitSlot.evening,
  }),
  SuggestedHabit('shower', 'shower', {HabitSlot.anytime}),
  SuggestedHabit('skincare', 'skincare', {
    HabitSlot.morning,
    HabitSlot.evening,
  }),
  SuggestedHabit('medication', 'medication', {
    HabitSlot.morning,
    HabitSlot.evening,
  }),
];
