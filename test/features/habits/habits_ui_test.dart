import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:opennutritracker/core/data/data_source/config_data_source.dart';
import 'package:opennutritracker/core/data/dbo/config_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_log_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/utils/calc/day_boundary_calc.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/habits/data/data_source/habit_data_source.dart';
import 'package:opennutritracker/features/habits/data/repository/habit_repository.dart';
import 'package:opennutritracker/features/habits/presentation/bloc/habits_bloc.dart';
import 'package:opennutritracker/features/habits/presentation/habits_screen.dart';
import 'package:opennutritracker/features/habits/presentation/widgets/habits_home_card.dart';
import 'package:opennutritracker/generated/l10n.dart';

import '../../helpers/fake_hive_db_provider.dart';

class _MemoryHabitDataSource extends HabitDataSource {
  _MemoryHabitDataSource() : super(FakeHiveDBProvider());

  final habits = <String, HabitDBO>{};
  final logs = <String, HabitLogDBO>{};

  @override
  List<HabitDBO> allHabits() => habits.values.toList();
  @override
  HabitDBO? getHabit(String id) => habits[id];
  @override
  Future<void> putHabits(Iterable<HabitDBO> rows) async {
    for (final row in rows) {
      habits[row.id] = row;
    }
  }

  @override
  Future<void> deleteHabit(String id) async => habits.remove(id);
  @override
  List<HabitLogDBO> allLogs() => logs.values.toList();
  @override
  HabitLogDBO? getLog(String habitId, String day) =>
      logs[HabitLogDBO.keyOf(habitId, day)];
  @override
  Future<void> putLogs(Iterable<HabitLogDBO> rows) async {
    for (final row in rows) {
      logs[row.storageKey] = row;
    }
  }

  @override
  Future<void> deleteLog(String habitId, String day) async =>
      logs.remove(HabitLogDBO.keyOf(habitId, day));
  @override
  Future<void> deleteLogsOf(String habitId) async =>
      logs.removeWhere((_, log) => log.habitId == habitId);
}

class _Config extends GetConfigUsecase {
  _Config(this.offsetHours)
    : super(ConfigRepository(ConfigDataSource(FakeHiveDBProvider())));

  final int offsetHours;

  @override
  Future<ConfigEntity> getConfig() async => ConfigEntity.fromConfigDBO(
    ConfigDBO.empty()..dayStartOffsetHours = offsetHours,
  );
}

void main() {
  late _MemoryHabitDataSource data;

  void register({int offsetHours = 0}) => locator.registerSingleton<HabitsBloc>(
    HabitsBloc(HabitRepository(data), _Config(offsetHours)),
  );

  setUp(() async {
    await initializeDateFormatting('es');
    data = _MemoryHabitDataSource();
    DayBoundaryCalc.clock = () => DateTime(2026, 3, 10, 2);
  });

  tearDown(() async {
    DayBoundaryCalc.clock = DateTime.now;
    await locator.reset();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.supportedLocales,
        routes: {NavigationOptions.habitsRoute: (_) => const HabitsScreen()},
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget home() => Scaffold(body: ListView(children: const [HabitsHomeCard()]));

  testWidgets('one tap on Home marks a habit and moves the count', (
    tester,
  ) async {
    register();
    await pump(tester, home());
    expect(find.text('0 de 8'), findsOneWidget);
    await tester.tap(find.byTooltip('Lavarse los dientes, Noche'));
    await tester.tap(find.byTooltip('Bañarse, Una vez al día'));
    await tester.pumpAndSettle();
    expect(find.text('2 de 8'), findsOneWidget);
    await tester.tap(find.byTooltip('Bañarse, Una vez al día'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 8'), findsOneWidget);
    expect(data.logs.keys, ['brush-teeth|2026-03-10']);
  });

  testWidgets('a late night belongs to the day the user set', (tester) async {
    register(offsetHours: 4);
    await pump(tester, home());
    await tester.tap(find.byTooltip('Rutina de skincare, Noche'));
    await tester.pumpAndSettle();
    expect(data.logs.keys, ['skincare|2026-03-09']);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    register();
    await pump(tester, home(), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Hábitos de hoy'));
    await tester.pumpAndSettle();
    expect(find.byType(HabitsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a past day can be corrected from the calendar', (tester) async {
    register();
    await pump(tester, const HabitsScreen());
    await tester.tap(find.text('Bañarse'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9'));
    await tester.pumpAndSettle();
    expect(find.text('Lunes, 9 de marzo'), findsOneWidget);
    await tester.ensureVisible(find.text('Una vez al día'));
    await tester.tap(find.text('Una vez al día'));
    await tester.pumpAndSettle();
    expect(data.logs.keys, ['shower|2026-03-09']);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('100'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds a habit of its own', (tester) async {
    register();
    await pump(tester, const HabitsScreen());
    await tester.tap(find.text('Agregar hábito'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Leer');
    await tester.pump();
    await tester.tap(find.text('Noche').last);
    await tester.pump();
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final added = data.habits.values.last;
    expect(added.name, 'Leer');
    expect(added.slots, ['evening']);
    expect(added.order, 4);
  });

  testWidgets('changing only the times keeps the translated title', (
    tester,
  ) async {
    register();
    await pump(tester, const HabitsScreen());
    await tester.tap(find.text('Bañarse'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar hábito'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mañana').last);
    await tester.pump();
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(data.habits['shower']!.name, isNull);
    expect(data.habits['shower']!.slots, ['morning']);
  });

  testWidgets('deleting asks first and returns to the list', (tester) async {
    register();
    await pump(tester, const HabitsScreen());
    await tester.tap(find.text('Medicamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar hábito'));
    await tester.pumpAndSettle();
    expect(data.habits['medication']!.removed, isFalse);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(HabitsScreen), findsOneWidget);
    expect(find.text('Medicamento'), findsNothing);
  });
}
