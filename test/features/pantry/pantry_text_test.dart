import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/pantry/domain/pantry_text.dart';

void main() {
  void reads(String text, List<(String, String?)> expected) => test(text, () {
    expect([
      for (final e in parsePantryText(text)) (e.name, e.amount),
    ], expected);
  });

  reads('6 huevos, medio kilo de pollo, 2 latas de atún y arroz', [
    ('Huevos', '6'),
    ('Pollo', 'medio kilo'),
    ('Atún', '2 latas'),
    ('Arroz', null),
  ]);
  reads('Tengo jitomates, cebolla y un aguacate', [
    ('Jitomates', null),
    ('Cebolla', null),
    ('Aguacate', '1'),
  ]);
  reads('En mi alacena hay lentejas\n1.5 kg de papa\n1 litro de leche', [
    ('Lentejas', null),
    ('Papa', '1.5 kg'),
    ('Leche', '1 litro'),
  ]);
  reads('kilo y medio de carne molida, 500g de queso panela', [
    ('Carne molida', 'kilo y medio'),
    ('Queso panela', '500g'),
  ]);
  reads('una bolsa de espinacas, unos limones, media papaya', [
    ('Espinacas', 'una bolsa'),
    ('Limones', null),
    ('Papaya', 'media'),
  ]);
  // Names that begin like an amount or an introduction.
  reads('gelatina, latte, una lechuga, unagi, elote, entero', [
    ('Gelatina', null),
    ('Latte', null),
    ('Lechuga', '1'),
    ('Unagi', null),
    ('Elote', null),
    ('Entero', null),
  ]);
  reads('jitomate, 4 jitomates', [('Jitomates', '4')]);
  reads('  , 12, ...', []);

  test('a very long name is cut to what storage takes', () {
    final entry = parsePantryText('arroz ${'muy ' * 100}').single;
    expect(entry.name.length, lessThanOrEqualTo(maxPantryNameLength));
  });
}
