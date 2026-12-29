/// Reads what someone has at home, told in their own words: "6 huevos, medio
/// kilo de pollo, 2 latas de atún y arroz".
library;

import 'package:opennutritracker/features/add_meal/util/spanish_food_text.dart';

typedef PantryEntry = ({String name, String? amount});

/// Longest name kept. Also keeps the storage key inside Hive's limit.
const maxPantryNameLength = 60;

final _opening = RegExp(
  r'^(?:(?:hoy|yo|tengo|hay|también|tambien|además|ademas|y|en|mi|la|el|'
  r'casa|alacena|despensa|cocina|refri|refrigerador|congelador|me|queda|'
  r'quedan|compré|compre)(?:[\s:]+|$))+',
  caseSensitive: false,
);

// A comma or point between digits is a decimal.
final _separator = RegExp(r'[;+\n•]|\.(?!\d)|(?<!\d),|,(?!\d)');
final _and = RegExp(r'\s+(?:y|e)\s+(?!medi[oa]\b)', caseSensitive: false);

const _number =
    r'(?:\d+(?:[.,/]\d+)?|[½¼¾⅓⅔]|un|una|unos|unas|dos|tres|cuatro|cinco|seis|'
    r'siete|ocho|nueve|diez|once|doce|quince|veinte|medio|media|cuarto|varios|'
    r'varias|algunos|algunas|poco|poca|muchos|muchas)';
const _measure =
    r'(?:kilos?|kgs?|kilogramos?|gramos?|grs?|g|litros?|lts?|l|mililitros?|ml|'
    r'latas?|bolsas?|bolsitas?|paquetes?|cajas?|frascos?|botes?|botellas?|'
    r'envases?|piezas?|pzas?|manojos?|tazas?|cucharadas?|rebanadas?|docenas?|'
    r'barras?|cartones?|cartón|carton|racimos?|cabezas?|filetes?|sobres?|'
    r'tallos?|dientes?|vasos?)';
final _amount = RegExp(
  '^((?:$_number(?:\\s+y\\s+medi[oa])?\\s*)*(?:$_measure\\b\\.?)?'
  r'(?:\s+y\s+medi[oa])?)\s+(?:de\s+)?(\S.*)$',
  caseSensitive: false,
  unicode: true,
);
final _startsWithAmount = RegExp(
  '^(?:$_number|$_measure)(?![a-záéíóúñ])',
  caseSensitive: false,
);

List<PantryEntry> parsePantryText(String input) {
  final entries = <String, PantryEntry>{};
  for (final segment in input.split(_separator)) {
    for (final part in segment.split(_and)) {
      final entry = _read(part.trim().replaceFirst(_opening, '').trim());
      if (entry != null) entries[pantryKey(entry.name)] = entry;
    }
  }
  return entries.values.toList();
}

PantryEntry? _read(String text) {
  var name = text;
  String? amount;
  if (_startsWithAmount.hasMatch(text)) {
    final match = _amount.firstMatch(text);
    if (match != null && match[1]!.trim().isNotEmpty) {
      amount = switch (match[1]!.trim().toLowerCase()) {
        'un' || 'una' => '1',
        'unos' || 'unas' => null,
        _ => match[1]!.trim(),
      };
      name = match[2]!.trim();
    }
  }
  if (name.length > maxPantryNameLength) {
    name = name.substring(0, maxPantryNameLength).trim();
  }
  if (pantryKey(name).isEmpty || !name.contains(RegExp('[a-zA-Z]'))) {
    return null;
  }
  return (name: name[0].toUpperCase() + name.substring(1), amount: amount);
}

/// One key for the ways to write one food: "Jitomates" and "jitomate".
String pantryKey(String name) => foldSpanish(
  name,
).split(' ').where((w) => w.isNotEmpty).map(stemSpanish).join(' ');
