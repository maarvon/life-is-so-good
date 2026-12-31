import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:opennutritracker/core/data/data_source/config_data_source.dart';
import 'package:opennutritracker/core/data/dbo/config_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/presentation/widgets/activity_vertial_list.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/steps/data/steps_repository.dart';
import 'package:opennutritracker/features/steps/presentation/steps_card.dart';
import 'package:opennutritracker/generated/l10n.dart';

import '../../helpers/fake_hive_db_provider.dart';
import '../../helpers/hive_test_setup.dart';

void main() {
  var boxTag = 0;
  late StepsRepository steps;
  late Box<int> box;
  final monday = DateTime(2026, 6, 15);

  setUpAll(registerHiveAdaptersOnce);

  Future<void> open({int dayStartMinutes = 0}) async {
    final tag = boxTag++;
    box = await Hive.openBox<int>('steps_$tag', bytes: Uint8List(0));
    final db = FakeHiveDBProvider(
      configBox: await Hive.openBox<ConfigDBO>(
        'steps_config_$tag',
        bytes: Uint8List(0),
      ),
      stepsBox: box,
    );
    final config = ConfigDataSource(db);
    await config.initializeConfig();
    if (dayStartMinutes != 0) {
      await config.setConfigDayStartOffset(
        dayStartMinutes ~/ 60,
        dayStartMinutes % 60,
      );
    }
    steps = StepsRepository(db, ConfigRepository(config));
    locator.registerSingleton<StepsRepository>(steps);
  }

  tearDown(() => locator.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    String language = 'es',
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        localizationsDelegates: S.localizationsDelegates,
        supportedLocales: S.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('StepsRepository', () {
    test('keeps one total per day', () async {
      await open();
      await steps.setSteps(monday, 4000);
      await steps.setSteps(monday, 6500);
      await steps.setSteps(DateTime(2026, 6, 16), 100);

      expect(await steps.stepsOn(monday), 6500);
      expect(await steps.stepsOn(DateTime(2026, 6, 17)), isNull);
    });

    test('a night before the day starts belongs to the day before', () async {
      await open(dayStartMinutes: 4 * 60);
      await steps.setSteps(DateTime(2026, 6, 16, 1, 30), 6500);

      expect(await steps.stepsOn(monday), 6500);
      expect(await steps.stepsOn(DateTime(2026, 6, 16)), isNull);
    });

    test('zero and null remove the total', () async {
      await open();
      await steps.setSteps(monday, 10);
      await steps.setSteps(monday, 0);
      expect(box.isEmpty, isTrue);
      await steps.setSteps(monday, 10);
      await steps.setSteps(monday, null);
      expect(box.isEmpty, isTrue);
    });

    test('rejects backup rows it would not have written', () {
      expect(
        () => StepsRepository.fromBackup({'day': '15/06/2026', 'steps': 1}),
        throwsFormatException,
      );
      expect(
        () => StepsRepository.fromBackup({'day': '2026-06-15', 'steps': -1}),
        throwsFormatException,
      );
    });
  });

  group('StepsCard', () {
    testWidgets('writes, corrects and removes the steps among the activities', (
      tester,
    ) async {
      await tester.runAsync(open);
      await pump(
        tester,
        ActivityVerticalList(
          day: monday,
          title: 'Actividad',
          userActivityList: const [],
          onItemLongPressedCallback: (_, _) {},
        ),
      );
      expect(find.text('Toca para anotarlos'), findsOneWidget);

      await tester.tap(find.byType(StepsCard));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '6500');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('6,500 pasos'), findsOneWidget);
      expect(box.get('2026-06-15'), 6500);

      await tester.tap(find.byType(StepsCard));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '6500'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('1 paso'), findsOneWidget);

      await tester.tap(find.byType(StepsCard));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quitar'));
      await tester.pumpAndSettle();
      expect(find.text('Toca para anotarlos'), findsOneWidget);
      expect(box.isEmpty, isTrue);
    });

    testWidgets('explains a number it cannot take', (tester) async {
      await tester.runAsync(open);
      await pump(tester, StepsCard(day: monday));
      await tester.tap(find.byType(StepsCard));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un número de hasta 200,000.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '999999');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un número de hasta 200,000.'), findsOneWidget);
      expect(box.isEmpty, isTrue);
    });

    testWidgets('shows the steps of the day it is moved to', (tester) async {
      await tester.runAsync(() async {
        await open();
        await steps.setSteps(monday, 6500);
      });
      await pump(tester, StepsCard(day: monday), language: 'en');
      expect(find.text('6,500 steps'), findsOneWidget);

      await pump(tester, StepsCard(day: DateTime(2026, 6, 16)), language: 'en');
      expect(find.text('Tap to write them down'), findsOneWidget);
    });

    testWidgets('two cards of one day agree', (tester) async {
      await tester.runAsync(open);
      await pump(
        tester,
        Column(
          children: [
            StepsCard(day: monday),
            StepsCard(day: DateTime(2026, 6, 15, 18)),
          ],
        ),
      );
      await steps.setSteps(monday, 300);
      await tester.pumpAndSettle();
      expect(find.text('300 pasos'), findsNWidgets(2));
    });

    testWidgets('fits large text on a narrow phone', (tester) async {
      await tester.runAsync(() async {
        await open();
        await steps.setSteps(monday, 123456);
      });
      await pump(tester, StepsCard(day: monday), textScale: 2);
      await tester.tap(find.byType(StepsCard));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
