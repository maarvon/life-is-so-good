import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/entity/recipe_ingredient_entity.dart';
import 'package:opennutritracker/core/domain/usecase/compute_recipe_nutrition_usecase.dart';
import 'package:opennutritracker/features/add_meal/data/dto/sp/sp_const.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_portion_entity.dart';
import 'package:opennutritracker/features/add_meal/util/spanish_food_text.dart';

enum PantryGroup { protein, grain, veg, fruit, dairy, other }

class PantryIngredient extends Equatable {
  final String id;
  final String name;

  /// The name inside a sentence, raw and once cooked.
  final String inSentence;
  final String cooked;
  final PantryGroup group;

  /// Its figures. Null for seasonings.
  final MealEntity? food;

  /// Taken for granted in any kitchen, so never reported missing.
  final bool isBasic;
  final List<Set<String>> _names;

  const PantryIngredient._(
    this.id,
    this.name,
    this.inSentence,
    this.cooked,
    this.group,
    this.food,
    this.isBasic,
    this._names,
  );

  @override
  List<Object?> get props => [id];
}

enum DishMeal { breakfast, lunch, dinner, snack }

class _Option {
  final PantryIngredient ingredient;
  final double grams;
  final String measure;

  const _Option(this.ingredient, this.grams, this.measure);
}

class _Slot {
  final bool isOptional;
  final List<_Option> options;

  const _Slot(this.isOptional, this.options);
}

class _Dish {
  final String id;
  final String name;
  final int minutes;
  final Set<DishMeal> meals;
  final List<_Slot> slots;
  final List<String> steps;
  final String? note;

  /// The slots named in the title, each alternative of which is its own dish.
  final List<int> varying;

  _Dish(
    this.id,
    this.name,
    this.minutes,
    this.meals,
    this.slots,
    this.steps,
    this.note,
  ) : varying = [
        for (final match in _placeholder.allMatches(name)) int.parse(match[1]!),
      ];
}

final _placeholder = RegExp(r'\{(\d)(c?)\}');

class DishItem extends Equatable {
  final PantryIngredient ingredient;
  final double grams;
  final String measure;
  final bool isOptional;
  final bool isAtHome;

  const DishItem({
    required this.ingredient,
    required this.grams,
    required this.measure,
    required this.isOptional,
    required this.isAtHome,
  });

  bool get isMissing => !isAtHome && !isOptional && !ingredient.isBasic;

  @override
  List<Object?> get props => [ingredient, grams, isOptional, isAtHome];
}

/// A dish with its alternatives settled for one kitchen. For one person.
class DishIdea extends Equatable {
  /// Names the dish and the alternatives in its title, not the kitchen, so a
  /// starred idea stays the same dish as the pantry changes.
  final String id;
  final String dishId;
  final String name;
  final int minutes;
  final Set<DishMeal> meals;
  final List<DishItem> items;
  final List<String> steps;
  final String? note;

  /// One portion, to log.
  final MealEntity meal;
  final double portionGrams;

  const DishIdea({
    required this.id,
    required this.dishId,
    required this.name,
    required this.minutes,
    required this.meals,
    required this.items,
    required this.steps,
    required this.note,
    required this.meal,
    required this.portionGrams,
  });

  List<DishItem> get missing => items.where((item) => item.isMissing).toList();

  /// What it uses from home, seasonings aside.
  int get foodsUsed => items
      .where(
        (item) =>
            item.isAtHome &&
            !item.ingredient.isBasic &&
            item.ingredient.food != null,
      )
      .length;

  double _portion(double? per100) => (per100 ?? 0) * portionGrams / 100;
  double get kcal => _portion(meal.nutriments.energyKcal100);
  double get protein => _portion(meal.nutriments.proteins100);
  double get fibre => _portion(meal.nutriments.fiber100);

  @override
  List<Object?> get props => [id, items];
}

/// Every ingredient and dish the pantry tab knows. See
/// `tool/dishes/README.md` for the asset.
class DishBook {
  /// The most that may be missing for a dish to be worth suggesting.
  static const maxMissing = 2;

  /// Variations of one dish listed at most, so tacos do not fill the page.
  static const _maxPerDish = 3;

  /// The least a phrase must agree with a name to be that ingredient.
  static const _minScore = 0.8;

  /// Words that describe an ingredient without making it another one.
  static final _descriptions = {
    for (final word in [
      'fresco', 'fresca', 'congelado', 'congelada', 'maduro', 'madura', //
      'grande', 'chico', 'chica', 'mediano', 'mediana', 'cocido', 'cocida',
      'crudo', 'cruda', 'picado', 'picada', 'entero', 'entera', 'natural',
      'light', 'hueso', 'piel', 'sin', 'lata', 'latas', 'bolsa', 'orgánico',
      'orgánica', 'desinfectado', 'desinfectada', 'horneado', 'horneada',
      'integral', 'aguado', 'criollo', 'rallado', 'rallada',
    ])
      stemSpanish(foldSpanish(word)),
  };

  final List<PantryIngredient> ingredients;
  final List<_Dish> _dishes;

  DishBook._(this.ingredients, this._dishes);

  factory DishBook.fromJson(
    Map<String, dynamic> json,
    Map<String, MealEntity> foods,
  ) {
    final ingredients = [
      for (final row
          in (json['ingredients'] as List).cast<Map<String, dynamic>>())
        _ingredient(row, foods),
    ];
    final byId = {for (final i in ingredients) i.id: i};
    return DishBook._(ingredients, [
      for (final row in (json['dishes'] as List).cast<Map<String, dynamic>>())
        _Dish(
          row['id'] as String,
          row['name'] as String,
          row['min'] as int,
          {for (final meal in row['for'] as List) DishMeal.values.byName(meal)},
          [for (final item in row['items'] as List) _slot(item, byId)],
          (row['steps'] as List).cast<String>(),
          row['note'] as String?,
        ),
    ]);
  }

  static PantryIngredient _ingredient(
    Map<String, dynamic> row,
    Map<String, MealEntity> foods,
  ) {
    final name = row['name'] as String;
    final inSentence = row['in'] as String? ?? name.toLowerCase();
    return PantryIngredient._(
      row['id'] as String,
      name,
      inSentence,
      row['cooked'] as String? ?? inSentence,
      PantryGroup.values.byName(row['group'] as String),
      row['food'] == null ? null : foods[row['food']],
      row['basic'] == true,
      [
        for (final known in [name, ...(row['also'] as List).cast<String>()])
          spanishFoodTokens(known),
      ],
    );
  }

  static _Slot _slot(String text, Map<String, PantryIngredient> byId) {
    final isOptional = text.startsWith('?');
    return _Slot(isOptional, [
      for (final option in text.substring(isOptional ? 1 : 0).split('|'))
        if (option.split(':') case [final id, final grams, final measure])
          _Option(byId[id]!, double.parse(grams), measure)
        else
          throw FormatException('Not id:grams:measure', option),
    ]);
  }

  /// The ingredient a pantry entry is, or null for one no dish uses.
  PantryIngredient? ingredientFor(String name) {
    final tokens = spanishFoodTokens(name);
    return _bestMatch(tokens) ??
        _bestMatch(
          tokens.where((token) => !_descriptions.contains(token)).toSet(),
        );
  }

  PantryIngredient? _bestMatch(Set<String> tokens) {
    PantryIngredient? best;
    var bestScore = _minScore;
    for (final ingredient in ingredients) {
      for (final name in ingredient._names) {
        final score = scoreSpanishTokens(name, tokens);
        if (score > bestScore) {
          best = ingredient;
          bestScore = score;
        }
      }
    }
    return best;
  }

  /// What can be cooked with [atHome] (ingredient ids), nearest first.
  ///
  /// Dishes that lack nothing lead; then those that use more of what is there.
  /// The dishes take turns, so the top of the list is not one dish varied.
  List<DishIdea> ideas(Set<String> atHome, {DishMeal? meal}) {
    final ranked = <(int turn, DishIdea idea)>[];
    for (final dish in _dishes) {
      if (meal != null && !dish.meals.contains(meal)) continue;
      final variations = [
        for (final choice in _choices(dish, atHome))
          _idea(dish, choice, atHome),
      ].where((i) => i.missing.length <= maxMissing && i.foodsUsed > 0);
      ranked.addAll(variations.sorted(_byNearness).take(_maxPerDish).indexed);
    }
    mergeSort(
      ranked,
      compare: (a, b) {
        final byMissing = a.$2.missing.length.compareTo(b.$2.missing.length);
        if (byMissing != 0) return byMissing;
        final byTurn = a.$1.compareTo(b.$1);
        return byTurn != 0 ? byTurn : _byNearness(a.$2, b.$2);
      },
    );
    return [for (final (_, idea) in ranked) idea];
  }

  /// The idea [id] names, for this kitchen. Null if the book dropped it.
  DishIdea? idea(String id, Set<String> atHome) {
    final [dishId, ...chosen] = id.split('/');
    final dish = _dishes.firstWhereOrNull((dish) => dish.id == dishId);
    if (dish == null || dish.varying.length != chosen.length) return null;
    final choice = <int, _Option>{};
    for (final (i, slot) in dish.varying.indexed) {
      final option = dish.slots[slot].options.firstWhereOrNull(
        (option) => option.ingredient.id == chosen[i],
      );
      if (option == null) return null;
      choice[slot] = option;
    }
    return _idea(dish, choice, atHome);
  }

  /// Every dish in every variation, whatever is at home.
  Iterable<DishIdea> get everyIdea sync* {
    final all = {for (final i in ingredients) i.id};
    for (final dish in _dishes) {
      for (final choice in _choices(dish, all)) {
        yield _idea(dish, choice, const {});
      }
    }
  }

  static int _byNearness(DishIdea a, DishIdea b) {
    final byMissing = a.missing.length.compareTo(b.missing.length);
    return byMissing != 0 ? byMissing : b.foodsUsed.compareTo(a.foodsUsed);
  }

  /// The ways to settle the slots in the title: each alternative at home, or
  /// the default when none is.
  static List<Map<int, _Option>> _choices(_Dish dish, Set<String> atHome) {
    var choices = [<int, _Option>{}];
    for (final slot in dish.varying) {
      final options = dish.slots[slot].options;
      final there = options.where((o) => atHome.contains(o.ingredient.id));
      choices = [
        for (final choice in choices)
          for (final option in there.isEmpty ? options.take(1) : there)
            {...choice, slot: option},
      ];
    }
    return choices;
  }

  static DishIdea _idea(
    _Dish dish,
    Map<int, _Option> choice,
    Set<String> atHome,
  ) {
    final used = {for (final option in choice.values) option.ingredient};
    final settled = <_Option>[];
    for (final (i, slot) in dish.slots.indexed) {
      final free = slot.options.where((o) => !used.contains(o.ingredient));
      final option =
          choice[i] ??
          free.firstWhereOrNull((o) => atHome.contains(o.ingredient.id)) ??
          free.firstOrNull ??
          slot.options.first;
      used.add(option.ingredient);
      settled.add(option);
    }
    final items = [
      for (final (i, option) in settled.indexed)
        DishItem(
          ingredient: option.ingredient,
          grams: option.grams,
          measure: option.measure,
          isOptional: dish.slots[i].isOptional,
          isAtHome: atHome.contains(option.ingredient.id),
        ),
    ];
    String fill(String text) {
      final filled = text.replaceAllMapped(_placeholder, (match) {
        final ingredient = settled[int.parse(match[1]!)].ingredient;
        return match[2]!.isEmpty ? ingredient.inSentence : ingredient.cooked;
      });
      return filled[0].toUpperCase() + filled.substring(1);
    }

    final id = [
      dish.id,
      for (final slot in dish.varying) choice[slot]!.ingredient.id,
    ].join('/');
    final name = fill(dish.name);
    // Extras count only when they are there to be added.
    final counted = items.where((item) => !item.isOptional || item.isAtHome);
    final nutrition = ComputeRecipeNutritionUseCase().compute([
      for (final item in counted)
        if (item.ingredient.food case final food?)
          RecipeIngredientEntity(
            snapshotMeal: food,
            amount: item.grams,
            unit: 'g',
            convertedAmountG: item.grams,
          ),
    ]);
    return DishIdea(
      id: id,
      dishId: dish.id,
      name: name,
      minutes: dish.minutes,
      meals: dish.meals,
      items: items,
      steps: [for (final step in dish.steps) fill(step)],
      note: dish.note,
      portionGrams: nutrition.totalWeightG,
      meal: MealEntity(
        code: 'dish-$id',
        name: name,
        url: null,
        mealQuantity: null,
        mealUnit: 'g',
        servingQuantity: nutrition.totalWeightG,
        servingUnit: 'g',
        servingSize: '1 porción',
        servingSizeIsLocalized: true,
        nutriments: nutrition.perHundredG,
        source: MealSourceEntity.fdc,
        backendSource: SPConst.mexicanFoodsSourceCode,
        portions: [
          MealPortionEntity(
            label: '1 porción',
            gramWeight: nutrition.totalWeightG,
            localized: true,
          ),
        ],
        detailed: true,
      ),
    );
  }
}

/// The meal a logged dish goes under. A snack before three is the midday one.
IntakeTypeEntity intakeTypeOf(DishMeal meal, DateTime now) => switch (meal) {
  DishMeal.breakfast => IntakeTypeEntity.breakfast,
  DishMeal.lunch => IntakeTypeEntity.lunch,
  DishMeal.dinner => IntakeTypeEntity.dinner,
  DishMeal.snack =>
    now.hour >= 4 && now.hour < 15
        ? IntakeTypeEntity.middaySnack
        : IntakeTypeEntity.snack,
};
