/// Reads a meal the way it is told in Spanish: "desayuné dos huevos con jamón
/// y una taza de café".
///
/// `parseMealText` keys off digits, commas and unit symbols so that it works
/// alike in every language. This runs in front of it, for Spanish only, and
/// rewrites what that parser cannot see: number words, "y" and "con" between
/// foods, and household measures. The numbers, bounds and units are still
/// the parser's.
library;

import 'package:opennutritracker/features/add_meal/util/meal_text_parser.dart';
import 'package:opennutritracker/features/add_meal/util/spanish_food_text.dart';

const _numberWords = <String, String>{
  'un': '1',
  'una': '1',
  'uno': '1',
  'dos': '2',
  'tres': '3',
  'cuatro': '4',
  'cinco': '5',
  'seis': '6',
  'siete': '7',
  'ocho': '8',
  'nueve': '9',
  'diez': '10',
  'doce': '12',
  'medio': '0.5',
  'media': '0.5',
};

/// Units written out, mapped to the symbol the parser reads.
const _unitWords = <String, String>{
  'gramo': 'g',
  'kilo': 'kg',
  'kilogramo': 'kg',
  'litro': 'l',
  'mililitro': 'ml',
};

/// Household measures, mapped to the word the catalogue's portions use.
///
/// Null means the measure says nothing beyond "one of these" ("un plato de
/// pozole", "una pieza de pan"): the count stays and the food's own default
/// portion answers it.
const _measures = <String, String?>{
  'taza': 'taza',
  'tacita': 'taza',
  'vaso': 'vaso',
  'vasito': 'vaso',
  'cucharada': 'cucharada',
  'cucharadita': 'cucharadita',
  'rebanada': 'rebanada',
  'rodaja': 'rebanada',
  'lata': 'lata',
  'botella': 'botella',
  'puño': 'puño',
  'pieza': 'pieza',
  'puñado': 'puño',
  'plato': null,
  'platito': null,
  'orden': null,
  'porción': null,
  'porcion': null,
  'pedazo': null,
  'trozo': null,
  'tazón': null,
  'tazon': null,
  'bowl': null,
};

/// How a meal is introduced. Dropped, because it names no food.
final _opening = RegExp(
  r'^(?:(?:hoy|ayer|en la mañana|por la mañana|para desayunar|de desayuno|'
  r'en el desayuno|mi desayuno fue|yo|me|desayun[eé]|almorc[eé]|com[ií]|'
  r'cen[eé]|tom[eé]|beb[ií]|prepar[eé]|fueron|fue|también|tambien|además|'
  r'ademas|luego|después|despues|y|con)(?:[\s:]+|$))+',
  caseSensitive: false,
);

/// A digit before and after a comma is a decimal; see `meal_text_parser`.
final _separator = RegExp(r'[;+\n.]+(?!\d)|(?<!\d),|,(?!\d)');
final _and = RegExp(r'\s+(?:y|e|más|mas)\s+', caseSensitive: false);
final _with = RegExp(r'\s+con\s+', caseSensitive: false);

/// Two halves after a number: "dos y media tazas", "2 y medio".
final _andAHalf = RegExp(
  r'\b(\d+|un|una|dos|tres|cuatro|cinco)\s+y\s+medi[oa]\b',
  caseSensitive: false,
);

/// "Dos tazas y media de café".
final _measureAndAHalf = RegExp(
  r'(?<!\p{L})(\d+|un|una|dos|tres|cuatro|cinco)\s+(\p{L}+)\s+y\s+medi[oa]'
  r'(?=\s+de\s)',
  caseSensitive: false,
  unicode: true,
);
final _quarterOf = RegExp(
  r'(?<!\p{L})(?:un\s+)?(cuarto|mitad)\s+de\s+(?:un[oa]?\s+)?',
  caseSensitive: false,
  unicode: true,
);
final _fraction = RegExp(r'(?:(\d+)\s+)?(\d)/(\d)(?!\d)');
const _fractionChars = {'½': '1/2', '¼': '1/4', '¾': '3/4', '⅓': '1/3'};

final _firstWord = RegExp(r'^(\S+)\s+(.+)$');
final _measure = RegExp(
  r'^(\d+(?:[.,]\d+)?)\s+(\p{L}+)\s+(?:de\s+)?(.+)$',
  unicode: true,
);

/// [isKnownDish] says whether a phrase is, as a whole, the name of one food.
/// It is what keeps "huevos con jamón" and "café con leche" in one piece
/// while "huevos con frijoles" becomes two foods.
MealTextParseResult parseSpanishMealText(
  String input, {
  required bool Function(String phrase) isKnownDish,
}) {
  final items = <ParsedMealItem>[];
  final errors = <MealTextParseError>[];

  final phrases = [
    for (final segment in _normalizeNumbers(input).split(_separator))
      ..._splitFoods(segment, isKnownDish),
  ];
  for (final phrase in phrases) {
    final (text, portion, countsPieces) = _readMeasure(phrase);
    final parsed = parseMealText(text);
    for (final item in parsed.items) {
      items.add(
        ParsedMealItem(
          query: item.query,
          quantity: item.quantity,
          unit: item.unit,
          portion: portion,
          countsPieces: countsPieces && item.quantity != null,
        ),
      );
    }
    // Every phrase is parsed on its own, so the parser counts each as item 1.
    final number = items.length + errors.length + 1;
    errors.addAll([
      for (final error in parsed.errors)
        switch (error) {
          InvalidFoodNameError() => InvalidFoodNameError(number),
          QuantityTooSmallError() => QuantityTooSmallError(number),
          QuantityTooLargeError(:final bound) => QuantityTooLargeError(
            number,
            bound,
          ),
        },
    ]);
  }
  return MealTextParseResult(items: items, errors: errors);
}

String _normalizeNumbers(String input) {
  var text = input;
  _fractionChars.forEach((char, value) {
    text = text.replaceAll(char, ' $value');
  });
  text = text.replaceAllMapped(_fraction, (m) {
    final divisor = int.parse(m[3]!);
    if (divisor == 0) return m[0]!;
    final value = int.parse(m[1] ?? '0') + int.parse(m[2]!) / divisor;
    return _decimal(value);
  });
  text = text.replaceAllMapped(
    _quarterOf,
    (m) => m[1]!.toLowerCase() == 'mitad' ? '0.5 ' : '0.25 ',
  );
  return text
      .replaceAllMapped(_andAHalf, (m) => _plusHalf(m[1]!))
      .replaceAllMapped(_measureAndAHalf, (m) => '${_plusHalf(m[1]!)} ${m[2]}');
}

String _plusHalf(String number) =>
    _decimal(double.parse(_numberWords[number.toLowerCase()] ?? number) + 0.5);

String _decimal(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : double.parse(value.toStringAsFixed(2)).toString();

Iterable<String> _splitFoods(
  String segment,
  bool Function(String) isKnownDish,
) sync* {
  final text = segment.trim().replaceFirst(_opening, '').trim();
  if (text.isEmpty) return;
  if (isKnownDish(_foodIn(text))) {
    yield text;
    return;
  }
  for (final part in text.split(_and)) {
    final trimmed = part.trim().replaceFirst(_opening, '').trim();
    if (trimmed.isEmpty) continue;
    yield* _splitWith(trimmed, isKnownDish);
  }
}

/// Splits on "con", keeping together the longest runs that name one dish.
///
/// When a run is not a food the catalogue knows, the phrase stays whole: the
/// other food sources may know it, and a wrong split would log a food nobody
/// ate.
List<String> _splitWith(String text, bool Function(String) isKnownDish) {
  final parts = text.split(_with);
  final groups = <String>[];
  var start = 0;
  while (start < parts.length) {
    var end = parts.length;
    while (end > start &&
        !isKnownDish(_foodIn(parts.sublist(start, end).join(' con ')))) {
      end--;
    }
    if (end == start) return [text];
    groups.add(parts.sublist(start, end).join(' con '));
    start = end;
  }
  return groups;
}

/// The phrase without its amount: "2 rebanadas de pan" is "pan".
String _foodIn(String phrase) {
  final items = parseMealText(_readMeasure(phrase).$1).items;
  return items.isEmpty ? phrase : items.first.query;
}

/// The phrase with its number in digits and its measure taken out, that
/// measure, and whether the number counts whole pieces.
(String, String?, bool) _readMeasure(String phrase) {
  var text = phrase.trim();
  final first = _firstWord.firstMatch(text);
  if (first != null) {
    final word = first[1]!.toLowerCase();
    final number = _numberWords[word];
    if (number != null) {
      text = '$number ${first[2]}';
    } else if (word == 'unos' || word == 'unas') {
      // "Some": an amount nobody stated, so none is recorded.
      text = first[2]!;
    }
  }
  final measured = _measure.firstMatch(text);
  if (measured != null) {
    final amount = measured[1]!;
    final food = measured[3]!;
    final unit = _named(measured[2]!, _unitWords.keys);
    if (unit != null) return ('$amount ${_unitWords[unit]} $food', null, false);
    final measure = _named(measured[2]!, _measures.keys);
    if (measure != null) {
      final portion = _measures[measure];
      // "2 piezas de pan" and "2 panes" are one amount.
      return portion == 'pieza'
          ? ('$amount $food', null, true)
          : ('$amount $food', portion, false);
    }
  }
  return (text, null, parseMealText(text).items.firstOrNull?.unit == null);
}

String? _named(String word, Iterable<String> known) {
  final stem = stemSpanish(foldSpanish(word));
  for (final name in known) {
    if (stemSpanish(foldSpanish(name)) == stem) return name;
  }
  return null;
}
