import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:opennutritracker/features/add_meal/data/data_sources/bundled_food_data_source.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';

class DishBookDataSource {
  static const assetPath = 'assets/foods/dishes.json';

  final BundledFoodDataSource _foods;
  Future<DishBook>? _book;

  DishBookDataSource(this._foods);

  Future<DishBook> load() => _book ??= _read();

  Future<DishBook> _read() async => DishBook.fromJson(
    jsonDecode(await rootBundle.loadString(assetPath, cache: false))
        as Map<String, dynamic>,
    await _foods.foodsById(),
  );
}
