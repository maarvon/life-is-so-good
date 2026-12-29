/// Accent-, plural- and typo-tolerant matching of Spanish food names, for
/// the food catalogue the app ships with.
///
/// Separate from `soft_text_score.dart`, which is language-neutral and scores
/// every other source. The bundled catalogue is Spanish by construction, so
/// it can afford Spanish rules: "café" and "cafe" are one word, "frijoles"
/// and "frijol" too, and "de" carries no meaning worth charging for.
library;

import 'dart:math' as math;

const _accents = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'í': 'i',
  'ï': 'i',
  'ó': 'o',
  'ö': 'o',
  'ú': 'u',
  'ü': 'u',
  'ñ': 'n',
};

/// Words that join a dish name together without naming anything.
const _joiningWords = {
  'a', 'al', 'con', 'de', 'del', 'e', 'el', 'en', 'la', 'las', 'lo', 'los', //
  'mi', 'mis', 'o', 'para', 'por', 'su', 'un', 'una', 'unas', 'unos', 'y',
};

final _nonWord = RegExp(r'[^a-z0-9]+');

/// Lower-case, without accents, with single spaces.
String foldSpanish(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(_accents[char] ?? char);
  }
  return buffer.toString().replaceAll(_nonWord, ' ').trim();
}

/// Brings a word and its plural to the same stem: frijol/frijoles,
/// tomate/tomates, nuez/nueces. The stem is only ever compared, never shown.
String stemSpanish(String word) {
  var stem = word;
  if (stem.length > 3 && stem.endsWith('s')) {
    stem = stem.substring(0, stem.length - 1);
  }
  if (stem.length > 3 && stem.endsWith('e')) {
    stem = stem.substring(0, stem.length - 1);
  }
  if (stem.endsWith('z')) stem = '${stem.substring(0, stem.length - 1)}c';
  return stem;
}

/// The stems in [text] that say something about the food.
Set<String> spanishFoodTokens(String text) => {
  for (final word in foldSpanish(text).split(' '))
    if (word.isNotEmpty && !_joiningWords.contains(word)) stemSpanish(word),
};

/// Shortest stem a typo is forgiven in. Below it one letter is the
/// difference between two foods: "res" and "ros", "pan" and "pay".
const _minTypoLength = 5;

double _similarity(String a, String b) {
  if (a == b) return 1.0;
  if (a.length < _minTypoLength || b.length < _minTypoLength) return 0.0;
  // A first letter is almost never the typo, and requiring it keeps
  // "salsa"/"balsa" pairs apart.
  if (a[0] != b[0]) return 0.0;
  return _withinOneEdit(a, b) ? 0.85 : 0.0;
}

bool _withinOneEdit(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  final shorter = math.min(a.length, b.length);
  while (i < shorter && a[i] == b[i]) {
    i++;
  }
  if (a.length == b.length) return a.substring(i + 1) == b.substring(i + 1);
  return a.length > b.length
      ? a.substring(i + 1) == b.substring(i)
      : a.substring(i) == b.substring(i + 1);
}

/// 0.0-1.0: how well [query] names [candidate], both as token sets.
double scoreSpanishTokens(Set<String> candidate, Set<String> query) {
  if (candidate.isEmpty || query.isEmpty) return 0.0;
  double best(String token, Set<String> against) => against.fold(
    0.0,
    (best, other) => math.max(best, _similarity(token, other)),
  );
  final matched =
      query.fold(0.0, (sum, t) => sum + best(t, candidate)) +
      candidate.fold(0.0, (sum, t) => sum + best(t, query));
  return matched / (query.length + candidate.length);
}

/// How sure a search can be that [query] means the food called [names]: the
/// best [scoreSpanishTokens] over them, squared.
///
/// Squared because the names are complete. "Canela" agrees with "rol de
/// canela" on two words of three, 0.67, and yet is another food; 0.44 puts
/// it below the resolver's confidence floor, so the row asks to be checked.
double scoreSpanishNames(Iterable<String> names, String query) {
  final queryTokens = spanishFoodTokens(query);
  final best = names.fold(
    0.0,
    (best, name) => math.max(
      best,
      scoreSpanishTokens(spanishFoodTokens(name), queryTokens),
    ),
  );
  return best * best;
}
