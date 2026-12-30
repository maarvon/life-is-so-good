import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/data/data_source/custom_meal_data_source.dart';
import 'package:opennutritracker/core/data/data_source/recipe_data_source.dart';
import 'package:opennutritracker/core/data/data_source/remote_search_cache_data_source.dart';
import 'package:opennutritracker/core/data/dbo/meal_dbo.dart';
import 'package:opennutritracker/core/data/dbo/recipe_dbo.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/domain/usecase/get_intake_usecase.dart';
import 'package:opennutritracker/core/utils/ai_credential_storage.dart';
import 'package:opennutritracker/features/add_meal/data/data_sources/bundled_food_data_source.dart';
import 'package:opennutritracker/features/add_meal/data/repository/products_repository.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/read_meal_photo_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/read_meal_text_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/resolve_parsed_meals_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/search_products_usecase.dart';
import 'package:opennutritracker/features/add_meal/presentation/bloc/bulk_add_bloc.dart';
import 'package:opennutritracker/features/add_meal/util/spanish_food_text.dart';
import 'package:opennutritracker/features/meal_detail/util/meal_quantity_converter.dart';

/// The whole "describe your meal" path over the food catalogue the app
/// ships: the Spanish reader, the search, the resolver and the amount each
/// row opens with. Only the network and the user's own data are faked.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Repository repository;
  late SearchProductsUseCase search;
  late ReadMealTextUseCase reader;

  setUp(() {
    final foods = BundledFoodDataSource();
    repository = _Repository();
    search = SearchProductsUseCase(
      repository,
      _NoIntake(),
      _NoCustomMeals(),
      _NoCache(),
      _NoRecipes(),
      _Config(),
      bundledFoods: foods,
      backendConnected: false,
    );
    reader = ReadMealTextUseCase(
      _NoModel(),
      (_) => throw StateError('no model is set up'),
      bundledFoods: foods,
    );
  });

  Future<List<BulkAddRow>> describe(String text) async {
    final bloc = BulkAddBloc(
      ResolveParsedMealsUseCase(search),
      reader,
      _NoPhoto(),
    );
    addTearDown(bloc.close);
    bloc.add(
      ParseBulkTextEvent(
        text: text,
        usesImperialUnits: false,
        localeCode: 'es',
      ),
    );
    final state = await bloc.stream.firstWhere((s) => s is BulkAddLoadedState);
    return (state as BulkAddLoadedState).rows;
  }

  double gramsOf(BulkAddRow row) => convertQuantityToBaseUnit(
    double.parse(row.amountText),
    row.effectiveUnit,
    row.meal!,
  );

  /// "food: grams" for every row that is ready to be logged as it stands.
  Future<List<String>> logged(String text) async => [
    for (final row in await describe(text))
      row.willBeLogged && !row.isLowConfidence
          ? '${row.meal!.name}: ${gramsOf(row).round()}'
          : 'NOT READY ${row.resolved.parsed.query} -> ${row.meal?.name}',
  ];

  const breakfasts = <String, List<String>>{
    'Desayuné dos huevos con jamón, frijoles, 3 tortillas de maíz y un café con leche':
        [
          'Huevo con jamón, chorizo o machaca: 150',
          'Frijoles de la olla: 180',
          'Tortilla de maíz: 84',
          'Café con leche: 248',
        ],
    'chilaquiles verdes con pollo, crema y queso': [
      'Chilaquiles con pollo (estimado): 315',
      'Crema ácida: 15',
      'Queso fresco: 21',
    ],
    'un plato de chilaquiles rojos y un vaso de jugo de naranja': [
      'Chilaquiles: 255',
      'Jugo de naranja: 248',
    ],
    'dos molletes con pico de gallo y café de olla': [
      'Molletes (estimado): 303',
      'Café con azúcar: 248',
    ],
    'un tamal de rajas con queso y un atole de vainilla': [
      'Tamal de queso: 179',
      'Atole: 248',
    ],
    'una concha y una taza de chocolate caliente': [
      'Concha: 93',
      'Chocolate caliente: 248',
    ],
    'licuado de plátano con avena': ['Licuado: 216'],
    'media papaya': ['Papaya: 165'],
    'una taza de papaya con granola y yogurt': [
      'Papaya: 165',
      'Granola: 110',
      'Yogur natural: 170',
    ],
    '2 rebanadas de pan tostado con mantequilla y mermelada': [
      'Pan tostado: 50',
      'Mantequilla: 14',
      'Mermelada: 20',
    ],
    'huevos rancheros, frijoles refritos y 2 tortillas': [
      'Huevos rancheros: 118',
      'Frijoles refritos: 260',
      'Tortilla de maíz: 56',
    ],
    '100 g de avena con leche': ['Avena con leche: 100'],
    'tres tacos al pastor y una coca': [
      'Taco de carne: 300',
      'Refresco de cola: 372',
    ],
    '2 quesadillas de queso oaxaca, salsa verde': [
      'Quesadilla: 120',
      'Salsa verde: 15',
    ],
    'torta de tamal y champurrado': [
      'Torta de tamal (estimado): 257',
      'Champurrado: 248',
    ],
    'fruta picada, 1/2 taza de granola y 2 cucharadas de miel': [
      'Fruta picada: 150',
      'Granola: 55',
      'Miel de abeja: 40',
    ],
    '2 hot cakes con miel de maple y un café americano sin azúcar': [
      'Hot cakes: 100',
      'Miel de maple: 20',
      'Café negro: 240',
    ],
    'una orden de enfrijoladas': ['Enfrijoladas (estimado): 249'],
    'huevos a la mexicana con frijoles': [
      'Huevo a la mexicana: 75',
      'Frijoles de la olla: 180',
    ],
    '4 galletas marías y un vaso de leche deslactosada': [
      'Galletas Marías: 22',
      'Leche deslactosada: 244',
    ],
    'cereal con leche y un plátano': [
      'Hojuelas de maíz: 30',
      'Leche entera: 244',
      'Plátano: 126',
    ],
    'sandwich de jamon, manzana, agua': [
      'Sándwich de jamón con queso: 135',
      'Manzana: 200',
      'Agua: 240',
    ],
    'huevo cosido y nopales asados': [
      'Huevo cocido: 50',
      'Nopales cocidos: 149',
    ],
    'pan con aguacate y huevo': [
      'Pan de caja blanco: 28',
      'Aguacate: 75',
      'Huevo frito: 55',
    ],
    'un bolillo con frijoles y queso': [
      'Bolillo: 117',
      'Frijoles de la olla: 180',
      'Queso fresco: 21',
    ],
    'cuarto de melon': ['Melón: 138'],
    'yogurt griego con fresas y nuez': [
      'Yogur griego natural: 150',
      'Fresas: 150',
      'Nuez: 28',
    ],
    '2 cucharaditas de azúcar': ['Azúcar: 8'],
    'pan dulce y cafe': ['Concha: 93', 'Café negro: 240'],
    'caldo de pollo con arroz': ['Caldo de pollo: 368', 'Arroz blanco: 158'],
    '5 fresas y 2 guayabas': ['Fresas: 90', 'Guayaba: 110'],
    'medio aguacate, medio litro de leche': [
      'Aguacate: 75',
      'Leche entera: 500',
    ],
    'un cuarto de kilo de queso fresco': ['Queso fresco: 250'],
    'Hoy desayuné: 1 huevo estrellado\n2 piezas de pan integral\ncafé': [
      'Huevo frito: 55',
      'Pan integral: 72',
      'Café negro: 240',
    ],
    'dos tazas y media de cafe': ['Café negro: 600'],
    '2 y media tazas de arroz': ['Arroz blanco: 395'],
    '1/2 bolillo, 1,5 tazas de frijoles': [
      'Bolillo: 59',
      'Frijoles de la olla: 270',
    ],
    'dos huevos estrellados con tocino y salsa roja': [
      'Huevo frito: 110',
      'Tocino: 8',
      'Salsa roja: 16',
    ],
    'huevos con frijoles refritos y crema': [
      'Huevo frito: 55',
      'Frijoles refritos: 260',
      'Crema ácida: 15',
    ],
    'platano macho frito con crema y azucar': [
      'Plátano macho frito: 25',
      'Crema ácida: 15',
      'Azúcar: 4',
    ],
    'avena con platano y canela': [
      'Avena con agua: 240',
      'Plátano: 126',
      'Canela en polvo: 3',
    ],
    'machaca con huevo, tortillas de harina': [
      'Huevo con jamón, chorizo o machaca: 75',
      'Tortilla de harina: 45',
    ],
    'gorditas de chicharrón': ['Gordita: 175'],
    'desayuné kimchi, arroz y sopa de algas': [
      'Kimchi: 60',
      'Arroz blanco: 158',
      'Miyeokguk: 392',
    ],
    'comí un bibimbap con kimchi y té de cebada': [
      'Bibimbap (estimado): 499',
      'Kimchi: 60',
      'Té de cebada (estimado): 240',
    ],
    'una orden de topokki y 3 mandu': ['Tteokbokki: 300', 'Mandu al vapor: 75'],
    'kimbap de atún y un shin ramyun con huevo': [
      'Kimbap de atún (estimado): 257',
      'Ramyeon con huevo (estimado): 650',
    ],
    'cené bulgogi con arroz': ['Arroz con bulgogi (estimado): 490'],
    '200 g de samgyeopsal, kimchi jjigae y una cerveza': [
      'Samgyeopsal: 200',
      'Kimchi jjigae (estimado): 400',
      'Cerveza: 360',
    ],
    'pollo frito': ['Pollo empanizado: 85'],
    'pollo frito coreano': ['Pollo frito coreano: 85'],
    'jajangmyeon y japchae': [
      'Jajangmyeon (estimado): 648',
      'Japchae (estimado): 230',
    ],
    'me comí un burrito de frijol con queso': [
      'Burrito de frijoles con queso: 190',
    ],
  };

  for (final MapEntry(key: text, value: expected) in breakfasts.entries) {
    test(text, () async => expect(await logged(text), expected));
  }

  test(
    'a food the catalogue only half knows is flagged, not assumed',
    () async {
      final row = (await describe('sushi de salmón')).single;
      expect(row.isLowConfidence, isTrue);
    },
  );

  test('a count of something only known by the cup is held back', () async {
    final row = (await describe('cinco ejotes')).single;
    expect(row.meal!.name, 'Ejotes');
    expect(row.willBeLogged, isFalse);
  });

  test('an everyday food goes before a product of the same name', () async {
    repository.packaged = [_product('Frijoles'), _product('Frijoles La Marca')];
    final row = (await describe('frijoles')).single;
    expect(row.meal!.name, 'Frijoles de la olla');
    expect(row.resolved.candidates.map((m) => m.name), contains('Frijoles'));
  });

  test('a product the catalogue does not have still wins', () async {
    repository.packaged = [_product('Queso panela')];
    final row = (await describe('queso panela')).single;
    expect(row.meal!.name, 'Queso panela');
  });

  test(
    'the food search finds a dish without accents or its first name',
    () async {
      Future<String?> first(String query) async =>
          (await search.searchFDCFoodByString(query)).meals.firstOrNull?.name;
      expect(await first('platano'), 'Plátano');
      expect(await first('telera'), 'Bolillo');
      expect(await first('chilaqiles'), 'Chilaquiles');
      expect(await first('xyz'), isNull);
    },
  );

  test('a build with no backend does not report it as failing', () async {
    final result = await search.searchFDCFoodByString('xyz');
    expect(result.remoteSourceFailed, isFalse);
    expect(result.remoteSourceEmpty, isTrue);
  });

  test('other languages keep the plain parser', () async {
    final reading = await reader.read(
      'eggs con jamón y toast',
      localeCode: 'en',
    );
    expect(reading.result.items.single.query, 'eggs con jamón y toast');
  });

  group('the catalogues', () {
    late List<(String, dynamic)> foods;

    setUpAll(() async {
      foods = [
        for (final catalogue in BundledFoodDataSource.catalogues)
          for (final food
              in (jsonDecode(await rootBundle.loadString(catalogue.assetPath))
                      as Map<String, dynamic>)['foods']
                  as List)
            (catalogue.codePrefix, food),
      ];
    });

    test('gives every name to one food only', () {
      final owners = <String, String>{};
      for (final (_, food) in foods) {
        for (final name in food['also'] as List) {
          final owner = owners.putIfAbsent(
            foldSpanish(name as String),
            () => food['id'] as String,
          );
          expect(owner, food['id'], reason: name);
        }
      }
    });

    test('finds every food by each of its names, with its energy', () async {
      final source = BundledFoodDataSource();
      final misses = <String>[];
      for (final (prefix, food) in foods) {
        for (final name in food['also'] as List) {
          final found = await source.search(name as String);
          if (found.first.code != '$prefix${food['id']}') {
            misses.add('$name -> ${found.first.name}');
          }
          expect(found.first.nutriments.energyKcal100, isNotNull);
          for (final portion in found.first.portions) {
            expect(portion.gramWeight, greaterThan(0), reason: name);
          }
        }
      }
      expect(misses, isEmpty);
    });
  });
}

MealEntity _product(String name) => MealEntity(
  code: name,
  name: name,
  url: null,
  mealQuantity: null,
  mealUnit: 'g',
  servingQuantity: null,
  servingUnit: 'g',
  servingSize: null,
  nutriments: MealNutrimentsEntity.empty(),
  source: MealSourceEntity.off,
);

class _Repository implements ProductsRepository {
  List<MealEntity> packaged = const [];

  @override
  Future<List<MealEntity>> getOFFProductsByString(String searchString) async =>
      packaged;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoIntake implements GetIntakeUsecase {
  @override
  Future<List<IntakeEntity>> getRecentIntake() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoCustomMeals implements CustomMealDataSource {
  @override
  List<MealDBO> getAllCustomMeals() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoRecipes implements RecipeDataSource {
  @override
  List<RecipeDBO> getAllRecipes() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoCache implements RemoteSearchCacheDataSource {
  @override
  List<MealDBO> getAllByMostRecentlyTouched() => const [];

  @override
  Future<void> cacheFromSearch(Iterable<MealDBO> meals) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _Config implements GetConfigUsecase {
  @override
  Future<ConfigEntity> getConfig() async =>
      ConfigEntity(true, true, false, AppThemeEntity.system);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoModel implements AiCredentialStorage {
  @override
  Future<AiSelection?> readSelection() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _NoPhoto implements ReadMealPhotoUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}
