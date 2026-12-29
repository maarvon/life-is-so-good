import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/add_meal/data/data_sources/bundled_food_data_source.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/features/pantry/data/dish_book_data_source.dart';
import 'package:opennutritracker/features/pantry/data/pantry_repository.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';
import 'package:opennutritracker/features/pantry/presentation/bloc/pantry_bloc.dart';
import 'package:opennutritracker/features/pantry/presentation/dish_idea_screen.dart';
import 'package:opennutritracker/features/pantry/presentation/pantry_page.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

class _Books extends Fake implements DishBookDataSource {
  _Books(this.book);
  final DishBook book;
  @override
  Future<DishBook> load() async => book;
}

class _Repository extends Fake implements PantryRepository {
  final items = <String, PantryItem>{};
  final starred = <String>{};

  @override
  List<PantryItem> getItems() => items.values.toList();
  @override
  Future<void> addItems(Iterable<PantryItem> added) async =>
      items.addAll({for (final item in added) item.key: item});
  @override
  Future<void> setAmount(PantryItem item, String? amount) async =>
      items[item.key] = PantryItem(name: item.name, amount: amount);
  @override
  Future<void> removeItem(PantryItem item) async => items.remove(item.key);
  @override
  Set<String> getFavouriteDishes() => {...starred};
  @override
  Future<void> setFavouriteDish(String id, {required bool favourite}) async =>
      favourite ? starred.add(id) : starred.remove(id);
}

class _MealDetailBloc extends Fake implements MealDetailBloc {
  final logged = <(IntakeTypeEntity, String, String, double)>[];
  bool fails = false;

  @override
  Future<void> addIntake(
    BuildContext context,
    String unit,
    String amountText,
    IntakeTypeEntity type,
    MealEntity meal,
    DateTime day,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (fails) throw StateError('disk full');
    final kcal =
        double.parse(amountText) * meal.nutriments.energyKcal100! / 100;
    logged.add((type, unit, meal.name!, kcal));
  }
}

class _HomeBloc extends Fake implements HomeBloc {
  int refreshes = 0;
  @override
  void add(HomeEvent event) => refreshes++;
}

class _DiaryBloc extends Fake implements DiaryBloc {
  @override
  void add(DiaryEvent event) {}
}

class _CalendarDayBloc extends Fake implements CalendarDayBloc {
  @override
  void add(CalendarDayEvent event) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DishBook book;
  late _Repository repository;
  late _MealDetailBloc details;
  late _HomeBloc home;

  setUpAll(() async {
    book = await DishBookDataSource(BundledFoodDataSource()).load();
  });
  tearDown(() => locator.reset());

  Future<void> pump(
    WidgetTester tester, {
    List<String> have = const [],
    double textScale = 1,
  }) async {
    repository = _Repository();
    await repository.addItems([
      for (final name in have) PantryItem(name: name),
    ]);
    locator
      ..registerSingleton<PantryBloc>(PantryBloc(repository, _Books(book)))
      ..registerSingleton<MealDetailBloc>(details = _MealDetailBloc())
      ..registerSingleton<HomeBloc>(home = _HomeBloc())
      ..registerSingleton<DiaryBloc>(_DiaryBloc())
      ..registerSingleton<CalendarDayBloc>(_CalendarDayBloc());
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          theme: buildAppTheme(AppPalette.light),
          locale: const Locale('es'),
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.supportedLocales,
          routes: {
            NavigationOptions.dishIdeaRoute: (_) => const DishIdeaScreen(),
          },
          home: const Scaffold(body: SafeArea(child: PantryPage())),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  DishIdea first() => locator<PantryBloc>().state.ideas.first;

  testWidgets('what is written becomes chips and dishes', (tester) async {
    await pump(tester);
    expect(find.textContaining('aquí verás platillos'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      '6 huevos, tortillas, jitomate, frijoles, nopales y gelatina',
    );
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    expect(find.byType(InputChip), findsNWidgets(6));
    expect(find.text('Tienes todo'), findsOneWidget);
    expect(find.text(first().name), findsOneWidget);

    await tester.tap(find.widgetWithText(InputChip, 'Gelatina'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ninguna receta lo usa'), findsOneWidget);
    await tester.tap(find.text('Quitar'));
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNWidgets(5));
  });

  testWidgets('foods can be ticked off a list', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Elegir de la lista'));
    await tester.pumpAndSettle();
    final chip = find.byType(FilterChip).first;
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(repository.items, hasLength(1));
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);
  });

  testWidgets('a starred dish stays when its food is gone', (tester) async {
    await pump(tester, have: ['huevo', 'jitomate', 'tortilla', 'frijoles']);
    final idea = first();
    await tester.tap(find.byTooltip('Agregar a favoritas').first);
    await tester.pumpAndSettle();
    expect(repository.starred, {idea.id});

    for (final item in repository.getItems()) {
      locator<PantryBloc>().add(PantryItemRemoved(item));
    }
    await tester.tap(find.text('Favoritas'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar de favoritas'), findsOneWidget);
    expect(find.textContaining('Te falta'), findsWidgets);
  });

  testWidgets('one tap logs a portion as dinner, and only once', (
    tester,
  ) async {
    await pump(tester, have: ['huevo', 'jitomate', 'tortilla', 'frijoles']);
    final idea = first();
    await tester.tap(find.text('Ya lo comí').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cené esto'));
    await tester.tap(find.text('Cené esto'));
    await tester.pumpAndSettle();

    final (type, unit, name, kcal) = details.logged.single;
    expect((type, unit, name), (IntakeTypeEntity.dinner, 'g', idea.name));
    expect(kcal, closeTo(idea.kcal, 1));
    expect(home.refreshes, 1);
    expect(find.textContaining('Registrado en Cena'), findsOneWidget);
    expect(find.text('Cené esto'), findsNothing);
  });

  testWidgets('the recipe shows its steps and logs too', (tester) async {
    await pump(tester, have: ['huevo', 'jitomate', 'tortilla', 'frijoles']);
    final idea = first();
    await tester.tap(find.text(idea.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desayuné esto'));
    await tester.pumpAndSettle();
    expect(details.logged.single.$1, IntakeTypeEntity.breakfast);
    await tester.scrollUntilVisible(
      find.text(idea.steps.last),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  });

  testWidgets('a failed log says so', (tester) async {
    await pump(tester, have: ['huevo', 'jitomate', 'tortilla', 'frijoles']);
    details.fails = true;
    await tester.tap(find.text('Ya lo comí').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comí esto'));
    await tester.pumpAndSettle();
    expect(details.logged, isEmpty);
    expect(find.textContaining('No se pudo registrar'), findsOneWidget);
  });

  testWidgets('large text fits a narrow phone', (tester) async {
    await pump(
      tester,
      have: ['huevo', 'jitomate', 'tortilla', 'frijoles'],
      textScale: 2,
    );
    await tester.ensureVisible(find.text('Ya lo comí').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya lo comí').first);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(first().name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(first().name));
    await tester.pumpAndSettle();
    expect(find.text('Desayuné esto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
