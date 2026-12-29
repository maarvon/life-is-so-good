import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/features/home/presentation/widgets/home_meals_card.dart';
import 'package:opennutritracker/generated/l10n.dart';

const _breakfast = IntakeTypeEntity.breakfast;
const _midday = IntakeTypeEntity.middaySnack;
const _lunch = IntakeTypeEntity.lunch;
const _afternoon = IntakeTypeEntity.snack;
const _dinner = IntakeTypeEntity.dinner;

Map<IntakeTypeEntity, bool> _day(Set<IntakeTypeEntity> logged) => {
  for (final meal in IntakeTypeEntity.values) meal: logged.contains(meal),
};

IntakeTypeEntity? _next(Map<IntakeTypeEntity, bool> day) =>
    homeMealStatuses(day).entries
        .where((entry) => entry.value == HomeMealStatus.next)
        .map((entry) => entry.key)
        .singleOrNull;

void main() {
  test('meals are declared in the order of the day', () {
    expect(IntakeTypeEntity.values, [
      _breakfast,
      _midday,
      _lunch,
      _afternoon,
      _dinner,
    ]);
  });

  group('homeMealStatuses', () {
    test('the first missing meal is next', () {
      expect(_next(_day({})), _breakfast);
      expect(_next(_day({_breakfast})), _lunch);
      expect(_next(_day({_breakfast, _lunch})), _dinner);
      expect(_next(_day({_breakfast, _lunch, _dinner})), isNull);
    });

    test('a skipped meal does not hold up the ones after it', () {
      expect(_next(_day({_lunch})), _dinner);
      expect(homeMealStatuses(_day({_lunch}))[_breakfast],
          HomeMealStatus.pending);
      expect(_next(_day({_lunch, _dinner})), _breakfast);
    });

    test('snacks are optional and never move what is next', () {
      final none = homeMealStatuses(_day({_breakfast, _lunch, _dinner}));
      expect(none[_midday], HomeMealStatus.optional);
      expect(none[_afternoon], HomeMealStatus.optional);

      final day = _day({_midday});
      expect(homeMealStatuses(day)[_midday], HomeMealStatus.logged);
      expect(_next(day), _breakfast);
    });

    test('a hidden meal is not next', () {
      expect(_next({_dinner: false}), _dinner);
    });
  });

  testWidgets('a missing meal opens logging, a logged one opens the Diary', (
    tester,
  ) async {
    final opened = <IntakeTypeEntity>[];
    var diary = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.supportedLocales,
        locale: const Locale('es'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeMealsCard(
              loggedByMeal: _day({_breakfast}),
              onLogMeal: opened.add,
              onOpenDiary: () => diary++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Listo'), findsOneWidget);
    expect(find.text('Siguiente'), findsOneWidget);
    expect(find.text('Sin registrar'), findsOneWidget);
    expect(find.text('Opcional'), findsNWidgets(2));

    await tester.tap(find.text('Desayuno'));
    expect(diary, 1);
    await tester.tap(find.text('Colación de mediodía'));
    await tester.tap(find.text('Colación de la tarde'));
    await tester.tap(find.text('Cena'));
    expect(opened, [_midday, _afternoon, _dinner]);
  });

  testWidgets('large text does not overflow a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [S.delegate],
        supportedLocales: S.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: Scaffold(
            body: HomeMealsCard(
              loggedByMeal: _day({_breakfast, _lunch, _dinner}),
              onLogMeal: (_) {},
              onOpenDiary: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
