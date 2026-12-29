import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';
import 'package:opennutritracker/features/pantry/domain/pantry_text.dart';

/// Something at home, as the user wrote it. What it is to a recipe is worked
/// out when read, so a later version can recognise more of what is stored.
class PantryItem extends Equatable {
  final String name;
  final String? amount;

  const PantryItem({required this.name, this.amount});

  String get key => pantryKey(name);

  factory PantryItem.fromJson(Map<String, dynamic> json) => PantryItem(
    name: json['name'] as String,
    amount: json['amount'] as String?,
  );

  Map<String, dynamic> toJson() => {'name': name, 'amount': ?amount};

  @override
  List<Object?> get props => [name, amount];
}

class PantryBackup {
  final List<PantryItem> items;
  final List<String> favouriteDishes;

  const PantryBackup(this.items, this.favouriteDishes);

  factory PantryBackup.fromJson(Map<String, dynamic> json) => PantryBackup([
    for (final item in (json['items'] as List).cast<Map<String, dynamic>>())
      PantryItem.fromJson(item),
  ], (json['favouriteDishes'] as List).cast<String>().toList());
}

class PantryRepository {
  final HiveDBProvider _db;

  PantryRepository(this._db);

  List<PantryItem> getItems() => [
    for (final value in _db.pantryBox.values)
      PantryItem.fromJson(jsonDecode(value) as Map<String, dynamic>),
  ]..sort((a, b) => a.key.compareTo(b.key));

  /// Adds [items]. One that is there already takes the new amount, if any.
  Future<void> addItems(Iterable<PantryItem> items) async {
    final box = _db.pantryBox;
    await box.putAll({
      for (final item in items)
        if (item.key.isNotEmpty &&
            (item.amount != null || !box.containsKey(item.key)))
          item.key: jsonEncode(item.toJson()),
    });
  }

  Future<void> setAmount(PantryItem item, String? amount) => _db.pantryBox.put(
    item.key,
    jsonEncode(PantryItem(name: item.name, amount: amount).toJson()),
  );

  Future<void> removeItem(PantryItem item) => _db.pantryBox.delete(item.key);

  Set<String> getFavouriteDishes() =>
      _db.favouriteDishBox.keys.cast<String>().toSet();

  Future<void> setFavouriteDish(String id, {required bool favourite}) =>
      favourite
      ? _db.favouriteDishBox.put(id, '')
      : _db.favouriteDishBox.delete(id);

  Map<String, dynamic> toBackup() => {
    'items': [for (final item in getItems()) item.toJson()],
    'favouriteDishes': getFavouriteDishes().toList(),
  };

  Future<void> restore(PantryBackup backup) async {
    await addItems(backup.items);
    await _db.favouriteDishBox.putAll({
      for (final id in backup.favouriteDishes) id: '',
    });
  }
}
