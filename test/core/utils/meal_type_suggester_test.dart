import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/entity/meal_pattern_entity.dart';
import 'package:opennutritracker/core/utils/meal_type_suggester.dart';

// Lock the time-of-day → meal-type ranges so a future tweak to the mapping
// trips a failing test instead of silently changing the default. The named
// hours in the boundary tests are the interesting ones: exactly on a range
// edge, and one hour on either side.
void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 6, 15, hour, minute);

  group('MealTypeSuggester.suggestFromTime', () {
    test('breakfast covers 04:00 through 10:59', () {
      expect(MealTypeSuggester.suggestFromTime(at(4)),
          IntakeTypeEntity.breakfast);
      expect(MealTypeSuggester.suggestFromTime(at(7)),
          IntakeTypeEntity.breakfast);
      expect(MealTypeSuggester.suggestFromTime(at(10, 59)),
          IntakeTypeEntity.breakfast);
    });

    test('midday snack covers 11:00 through 12:59', () {
      expect(MealTypeSuggester.suggestFromTime(at(11)),
          IntakeTypeEntity.middaySnack);
      expect(MealTypeSuggester.suggestFromTime(at(12, 59)),
          IntakeTypeEntity.middaySnack);
    });

    test('lunch covers 13:00 through 16:59', () {
      expect(
          MealTypeSuggester.suggestFromTime(at(13)), IntakeTypeEntity.lunch);
      expect(MealTypeSuggester.suggestFromTime(at(16, 59)),
          IntakeTypeEntity.lunch);
    });

    test('afternoon snack covers 17:00 through 18:59', () {
      expect(
          MealTypeSuggester.suggestFromTime(at(17)), IntakeTypeEntity.snack);
      expect(MealTypeSuggester.suggestFromTime(at(18, 59)),
          IntakeTypeEntity.snack);
    });

    test('dinner covers 19:00 through 03:59', () {
      expect(
          MealTypeSuggester.suggestFromTime(at(19)), IntakeTypeEntity.dinner);
      expect(MealTypeSuggester.suggestFromTime(at(23, 59)),
          IntakeTypeEntity.dinner);
      expect(
          MealTypeSuggester.suggestFromTime(at(0)), IntakeTypeEntity.dinner);
      expect(MealTypeSuggester.suggestFromTime(at(3, 59)),
          IntakeTypeEntity.dinner);
    });
  });

  // #1305: a meal at a 0 % share has no section on Home or in the Diary
  // unless something is logged in it, so the suggestion must not steer food
  // into it. It moves to the enabled meal whose time window is nearest.
  group('MealTypeSuggester.suggestFromTime with meal shares', () {
    IntakeTypeEntity suggest(DateTime now, Map<String, int> shares) =>
        MealTypeSuggester.suggestFromTime(now, mealSharesPct: shares);

    Map<String, int> shares({
      int breakfast = 30,
      int lunch = 40,
      int dinner = 20,
      int snack = 10,
    }) =>
        {
          ConfigEntity.mealKeyBreakfast: breakfast,
          ConfigEntity.mealKeyLunch: lunch,
          ConfigEntity.mealKeyDinner: dinner,
          ConfigEntity.mealKeySnack: snack,
        };

    test('every share above 0 keeps the time-of-day mapping', () {
      for (var hour = 0; hour < 24; hour++) {
        expect(
          suggest(at(hour, 30), shares()),
          MealTypeSuggester.suggestFromTime(at(hour, 30)),
          reason: 'hour $hour',
        );
      }
    });

    test('OMAD suggests dinner at any hour', () {
      final omad = MealPatternEntity.omad.toSharesMap();
      for (var hour = 0; hour < 24; hour++) {
        expect(suggest(at(hour), omad), IntakeTypeEntity.dinner,
            reason: 'hour $hour');
      }
    });

    test('two-meal splits the lunch window between its neighbours', () {
      final twoMeal = MealPatternEntity.twoMeal.toSharesMap();
      // Lunch runs 13:00–16:59, between the two snacks.
      expect(suggest(at(13), twoMeal), IntakeTypeEntity.middaySnack);
      expect(suggest(at(14, 59), twoMeal), IntakeTypeEntity.middaySnack);
      expect(suggest(at(15), twoMeal), IntakeTypeEntity.snack);
      expect(suggest(at(16, 59), twoMeal), IntakeTypeEntity.snack);
      // Outside the lunch window nothing changes.
      expect(suggest(at(7), twoMeal), IntakeTypeEntity.breakfast);
      expect(suggest(at(19), twoMeal), IntakeTypeEntity.dinner);
    });

    test('a disabled breakfast moves to the nearer of dinner and midday snack',
        () {
      final noBreakfast = shares(breakfast: 0);
      // Dinner ends at 03:59, the midday snack starts at 11:00.
      expect(suggest(at(5), noBreakfast), IntakeTypeEntity.dinner);
      expect(suggest(at(9), noBreakfast), IntakeTypeEntity.middaySnack);
    });

    test('a disabled dinner wraps across midnight to the nearest meal', () {
      final noDinner = shares(dinner: 0);
      // The afternoon snack ends at 18:59, breakfast starts at 04:00.
      expect(suggest(at(22), noDinner), IntakeTypeEntity.snack);
      expect(suggest(at(1), noDinner), IntakeTypeEntity.breakfast);
    });

    test('disabled snacks move to the nearest meal', () {
      final noSnack = shares(snack: 0);
      expect(suggest(at(11, 30), noSnack), IntakeTypeEntity.breakfast);
      expect(suggest(at(12, 30), noSnack), IntakeTypeEntity.lunch);
      expect(suggest(at(17, 30), noSnack), IntakeTypeEntity.lunch);
      expect(suggest(at(18, 30), noSnack), IntakeTypeEntity.dinner);
    });

    test('all shares at 0 falls back to the time-of-day mapping', () {
      final none = shares(breakfast: 0, lunch: 0, dinner: 0, snack: 0);
      expect(suggest(at(7), none), IntakeTypeEntity.breakfast);
      expect(suggest(at(12), none), IntakeTypeEntity.middaySnack);
      expect(suggest(at(15), none), IntakeTypeEntity.lunch);
      expect(suggest(at(19), none), IntakeTypeEntity.dinner);
      expect(suggest(at(18), none), IntakeTypeEntity.snack);
    });

    test('a missing share counts as 0, matching the Home and Diary sections',
        () {
      final partial = {ConfigEntity.mealKeyDinner: 100};
      expect(suggest(at(7), partial), IntakeTypeEntity.dinner);
      expect(suggest(at(7), const {}), IntakeTypeEntity.breakfast);
    });
  });
}
