import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/body_weight_unit_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/entity/user_gender_entity.dart';
import 'package:opennutritracker/core/domain/usecase/import_workouts_usecase.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/fasting/presentation/bloc/fasting_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/home/home_page.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

class _HomeBloc extends Fake implements HomeBloc {
  _HomeBloc(this.state);

  @override
  final HomeState state;
  @override
  Stream<HomeState> get stream => const Stream.empty();
}

class _HabitsBloc extends Fake implements HabitsBloc {
  @override
  HabitsState get state => const HabitsInitial();
  @override
  Stream<HabitsState> get stream => const Stream.empty();
  @override
  void add(HabitsEvent event) {}
}

class _FastingBloc extends Fake implements FastingBloc {
  @override
  FastingState get state => const FastingInitial();
  @override
  Stream<FastingState> get stream => const Stream.empty();
  @override
  void add(FastingEvent event) {}
  @override
  Future<void> close() async {}
}

class _NoWorkouts extends Fake implements ImportWorkoutsUsecase {
  @override
  Future<int> importIfDue() async => 0;
}

IntakeEntity _intake(IntakeTypeEntity type, String name) => IntakeEntity(
  id: name,
  unit: 'g',
  amount: 100,
  type: type,
  dateTime: DateTime(2026, 6, 15, 8),
  meal: MealEntity(
    code: name,
    name: name,
    url: null,
    mealQuantity: '100',
    mealUnit: 'g',
    servingQuantity: null,
    servingUnit: 'g',
    servingSize: '100 g',
    nutriments: MealNutrimentsEntity(
      energyKcal100: 200,
      carbohydrates100: 20,
      fat100: 10,
      proteins100: 5,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    ),
    source: MealSourceEntity.custom,
  ),
);

HomeLoadedState _state({
  List<IntakeEntity> breakfast = const [],
  List<IntakeEntity> snack = const [],
  int snackSharePct = 10,
}) => HomeLoadedState(
  showDisclaimerDialog: false,
  totalKcalDaily: 2000,
  totalKcalLeft: 1550,
  totalKcalSupplied: 450,
  totalKcalBurned: 0,
  totalCarbsIntake: 48,
  totalFatsIntake: 16,
  totalProteinsIntake: 22,
  totalCarbsGoal: 250,
  totalFatsGoal: 60,
  totalProteinsGoal: 90,
  userActivityList: const [],
  breakfastIntakeList: breakfast,
  lunchIntakeList: const [],
  dinnerIntakeList: const [],
  snackIntakeList: snack,
  middaySnackIntakeList: const [],
  usesImperialUnits: false,
  bodyWeightUnit: BodyWeightUnit.kg,
  userWeightKg: 60,
  breakfastSharePct: 30,
  lunchSharePct: 40,
  dinnerSharePct: 20,
  snackSharePct: snackSharePct,
  userGender: UserGenderEntity.female,
  userCaloriesProfile: null,
  waterMlToday: 500,
  waterGoalMl: 2000,
  waterIntakes: const [],
  showActivityTracking: false,
);

void main() {
  tearDown(() => locator.reset());

  Future<void> pump(WidgetTester tester, HomeLoadedState state) async {
    locator
      ..registerSingleton<HomeBloc>(_HomeBloc(state))
      ..registerSingleton<HabitsBloc>(_HabitsBloc())
      ..registerFactory<FastingBloc>(_FastingBloc.new)
      ..registerSingleton<ImportWorkoutsUsecase>(_NoWorkouts());
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          theme: buildAppTheme(AppPalette.light),
          debugShowCheckedModeBanner: false,
          locale: const Locale('es'),
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.supportedLocales,
          home: Scaffold(body: HomePage(onOpenDiary: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Home shows where each meal stands, never what was eaten', (
    tester,
  ) async {
    await pump(
      tester,
      _state(breakfast: [_intake(IntakeTypeEntity.breakfast, 'Chilaquiles')]),
    );

    expect(find.text('Chilaquiles'), findsNothing);
    final tops = [
      'Desayuno',
      'Colación de mediodía',
      'Almuerzo',
      'Colación de la tarde',
      'Cena',
    ].map((meal) => tester.getTopLeft(find.text(meal)).dy).toList();
    expect(tops, [...tops]..sort());
    expect(find.text('Listo'), findsOneWidget);
    expect(find.text('Siguiente'), findsOneWidget);
  });

  testWidgets('snacks turned off stay hidden unless they hold food', (
    tester,
  ) async {
    await pump(
      tester,
      _state(
        snack: [_intake(IntakeTypeEntity.snack, 'Manzana')],
        snackSharePct: 0,
      ),
    );

    expect(find.text('Colación de mediodía'), findsNothing);
    expect(find.text('Colación de la tarde'), findsOneWidget);
  });
}
