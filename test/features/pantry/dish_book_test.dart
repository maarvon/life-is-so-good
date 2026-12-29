import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/features/add_meal/data/data_sources/bundled_food_data_source.dart';
import 'package:opennutritracker/features/pantry/data/dish_book_data_source.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DishBook book;
  setUpAll(() async {
    book = await DishBookDataSource(BundledFoodDataSource()).load();
  });

  Set<String> kitchen(List<String> names) => {
    for (final name in names) book.ingredientFor(name)!.id,
  };

  test('every ingredient but the seasonings has its figures', () {
    expect(
      [
        for (final i in book.ingredients)
          if (i.food == null) i.id,
      ],
      ['ajo', 'cilantro', 'canela', 'sal'],
    );
  });

  test('ingredients are recognised as people write them', () {
    String? id(String name) => book.ingredientFor(name)?.id;
    expect(
      {
        for (final name in [
          'Huevos', 'jitomates', 'Pechuga de pollo', 'pollo congelado', //
          'frijoles negros', 'Queso Oaxaca', 'queso panela', 'queso',
          'atún', 'tortillas', 'tortillas de harina', 'arroz integral',
          'leche deslactosada', 'espinaca', 'nopalitos', 'aguacates',
          'carne molida', 'bistec', 'chile poblano', 'chiles', 'papa',
          'aceite de oliva', 'yogurt griego', 'pan integral', 'brocoli',
        ])
          name: id(name),
      },
      {
        'Huevos': 'huevo',
        'jitomates': 'jitomate',
        'Pechuga de pollo': 'pollo',
        'pollo congelado': 'pollo',
        'frijoles negros': 'frijol',
        'Queso Oaxaca': 'queso-asadero',
        'queso panela': 'queso-fresco',
        'queso': 'queso-fresco',
        'atún': 'atun',
        'tortillas': 'tortilla-maiz',
        'tortillas de harina': 'tortilla-harina',
        'arroz integral': 'arroz',
        'leche deslactosada': 'leche',
        'espinaca': 'espinaca',
        'nopalitos': 'nopal',
        'aguacates': 'aguacate',
        'carne molida': 'carne-molida',
        'bistec': 'bistec',
        'chile poblano': 'poblano',
        'chiles': 'chile',
        'papa': 'papa',
        'aceite de oliva': 'aceite',
        'yogurt griego': 'yogur',
        'pan integral': 'pan-integral',
        'brocoli': 'brocoli',
      },
    );
    for (final other in ['leche de coco', 'chocolate', 'vino', 'refresco']) {
      expect(id(other), isNull, reason: other);
    }
  });

  test('every ingredient answers to its own name', () {
    for (final i in book.ingredients) {
      expect(book.ingredientFor(i.name), i);
    }
  });

  test('every variation of every dish is what the app calls nutritious', () {
    final problems = <String>[];
    var count = 0;
    for (final idea in book.everyIdea) {
      count++;
      double part(double? per100) => (per100 ?? 0) * idea.portionGrams / 100;
      final nutriments = idea.meal.nutriments;
      final snack =
          idea.meals.length == 1 && idea.meals.first == DishMeal.snack;
      final plants = idea.items.where(
        (item) =>
            !item.isOptional &&
            ({
                  PantryGroup.veg,
                  PantryGroup.fruit,
                }.contains(item.ingredient.group) ||
                {'frijol', 'lenteja', 'garbanzo'}.contains(item.ingredient.id)),
      );
      final ok = snack
          ? idea.kcal <= 350 && (idea.protein >= 3 || idea.fibre >= 3)
          : idea.kcal >= 250 &&
                idea.kcal <= 700 &&
                idea.protein >= 11 &&
                idea.fibre >= 3 &&
                part(nutriments.saturatedFat100) <= 10 &&
                part(nutriments.sodium100) <= 1100 &&
                plants.isNotEmpty;
      if (!ok) {
        problems.add(
          '${idea.name}: ${idea.kcal.round()} kcal, '
          '${idea.protein.round()} g protein, '
          '${idea.fibre.toStringAsFixed(1)} g fibre, '
          '${part(nutriments.saturatedFat100).round()} g saturated, '
          '${part(nutriments.sodium100).round()} mg sodium',
        );
      }
      for (final text in [idea.name, ...idea.steps]) {
        expect(text, isNot(contains('{')), reason: idea.id);
      }
      expect(
        idea.items.map((item) => item.ingredient.id).toSet(),
        hasLength(idea.items.length),
        reason: '${idea.id} asks for one ingredient twice',
      );
      expect(book.idea(idea.id, const {}), idea);
    }
    expect(problems, isEmpty);
    expect(count, greaterThan(200));
  });

  group('ideas', () {
    test('an empty pantry has none', () {
      expect(book.ideas(const {}), isEmpty);
      expect(book.ideas(kitchen(['aceite', 'sal'])), isEmpty);
    });

    test('what can be cooked now leads, then what lacks least', () {
      final ideas = book.ideas(
        kitchen([
          'huevo', 'tortillas', 'frijoles', 'jitomate', 'pollo', 'nopales', //
          'aguacate', 'arroz',
        ]),
      );
      final missing = ideas.map((idea) => idea.missing.length).toList();
      expect(missing.first, 0);
      expect(missing, [...missing]..sort());
      expect(missing.last, lessThanOrEqualTo(DishBook.maxMissing));
      expect(
        ideas.where((idea) => idea.missing.isEmpty).map((idea) => idea.name),
        containsAll([
          'Huevos a la mexicana con frijoles',
          'Tacos de pollo con nopales',
          'Tazón de frijoles, arroz y aguacate',
        ]),
      );
      expect(ideas.map((idea) => idea.id).toSet(), hasLength(ideas.length));
      expect(ideas.take(5).map((idea) => idea.dishId).toSet(), hasLength(5));
    });

    test('basics are never missing and seasonings are extras', () {
      final idea = book
          .ideas(kitchen(['huevo', 'jitomate', 'frijol', 'tortillas']))
          .firstWhere((idea) => idea.dishId == 'huevos-mexicana');
      expect(idea.missing, isEmpty);
    });

    test('names what is missing', () {
      final idea = book
          .ideas(kitchen(['huevo', 'jitomate', 'tortillas']))
          .firstWhere((idea) => idea.dishId == 'huevos-mexicana');
      expect(idea.missing.map((item) => item.ingredient.id), ['frijol']);
    });

    test('keeps to the meal asked for', () {
      final atHome = kitchen(['yogurt', 'papaya', 'avena', 'huevo', 'pan']);
      for (final meal in DishMeal.values) {
        for (final idea in book.ideas(atHome, meal: meal)) {
          expect(idea.meals, contains(meal));
        }
      }
    });

    test('a starred dish outlives the food for it, and a dropped one', () {
      final id = book
          .ideas(kitchen(['pollo', 'nopales', 'tortillas', 'aguacate']))
          .firstWhere((idea) => idea.dishId == 'tacos')
          .id;
      expect(book.idea(id, const {})!.name, 'Tacos de pollo con nopales');
      expect(book.idea('gone/pollo', const {}), isNull);
      expect(book.idea('tacos/pollo', const {}), isNull);
      expect(book.idea('tacos/pollo/gone', const {}), isNull);
    });
  });

  test('a snack is logged as the one for the time of day', () {
    DateTime at(int hour) => DateTime(2026, 3, 10, hour);
    expect(intakeTypeOf(DishMeal.snack, at(12)), IntakeTypeEntity.middaySnack);
    expect(intakeTypeOf(DishMeal.snack, at(18)), IntakeTypeEntity.snack);
    expect(intakeTypeOf(DishMeal.dinner, at(12)), IntakeTypeEntity.dinner);
  });
}
