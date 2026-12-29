import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/features/reminders/data/data_source/reminder_data_source.dart';
import 'package:opennutritracker/features/reminders/data/repository/reminder_repository.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/reminders/domain/reminder_scheduler.dart';
import 'package:opennutritracker/features/reminders/presentation/bloc/reminders_bloc.dart';
import 'package:opennutritracker/features/reminders/presentation/reminder_edit_screen.dart';
import 'package:opennutritracker/features/reminders/presentation/reminders_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';

import '../../helpers/fake_hive_db_provider.dart';

class _Memory extends ReminderDataSource {
  _Memory() : super(FakeHiveDBProvider());

  final rows = <String, ReminderDBO>{};

  @override
  List<ReminderDBO> all() => rows.values.toList();
  @override
  ReminderDBO? get(String id) => rows[id];
  @override
  Future<void> putAll(Iterable<ReminderDBO> reminders) async {
    for (final reminder in reminders) {
      rows[reminder.id] = reminder;
    }
  }

  @override
  Future<void> delete(String id) async => rows.remove(id);
}

class _Scheduler implements ReminderScheduler {
  int syncs = 0;
  bool fails = false;

  @override
  Future<void> sync() async {
    syncs++;
    if (fails) throw StateError('no alarms');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications extends NotificationService {
  bool allowed = true;
  final shown = <(String, String, String?)>[];

  @override
  Future<bool> requestPermission() async => allowed;
  @override
  Future<bool> areNotificationsAllowed() async => allowed;
  @override
  Future<void> showReminderNow({
    required String title,
    required String body,
    required String? imagePath,
    required String channelName,
    required String channelDescription,
  }) async => shown.add((title, body, imagePath));
}

void main() {
  late _Memory data;
  late _Scheduler scheduler;
  late _Notifications notifications;

  setUp(() {
    data = _Memory();
    scheduler = _Scheduler();
    notifications = _Notifications();
    locator.registerSingleton<NotificationService>(notifications);
    locator.registerFactory(
      () => RemindersBloc(ReminderRepository(data), scheduler, notifications),
    );
  });

  tearDown(locator.reset);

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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            alwaysUse24HourFormat: true,
          ),
          child: child!,
        ),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  void add(ReminderEntity reminder) =>
      data.rows[reminder.id] = reminder.toDBO();

  testWidgets('writes a reminder with its own message and time', (
    tester,
  ) async {
    await pump(tester, const RemindersScreen());
    await tester.tap(find.text('Nuevo recordatorio'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hora de brillar');
    await tester.enterText(find.byType(TextField).last, 'Tú puedes');
    await tester.pump();
    // Without a time there is nothing to schedule.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Agregar hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final saved = data.rows.values.single;
    expect((saved.title, saved.message), ('Hora de brillar', 'Tú puedes'));
    expect(saved.times, hasLength(1));
    expect(saved.enabled, isTrue);
    expect(find.text('Hora de brillar'), findsOneWidget);
  });

  testWidgets('removing a time keeps the others and the app text', (
    tester,
  ) async {
    add(const ReminderEntity(id: 'daily-meals', times: [480, 1200]));
    await pump(tester, const RemindersScreen());
    expect(find.text('8:00 · 20:00'), findsOneWidget);
    await tester.tap(find.text('8:00 · 20:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar hora').first);
    await tester.pump();
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final saved = data.rows.values.single;
    expect(saved.times, [1200]);
    expect((saved.title, saved.message), (null, null));
  });

  testWidgets('the switch pauses a reminder', (tester) async {
    add(const ReminderEntity(id: 'a', title: 'Agua', times: [480]));
    await pump(tester, const RemindersScreen());
    final before = scheduler.syncs;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(data.rows['a']!.enabled, isFalse);
    expect(scheduler.syncs, before + 1);
  });

  testWidgets('says when Android blocks or fails', (tester) async {
    notifications.allowed = false;
    await pump(tester, const RemindersScreen());
    expect(find.text('Abrir ajustes'), findsOneWidget);
    notifications.allowed = true;
    scheduler.fails = true;
    await pump(tester, const SizedBox());
    await pump(tester, const RemindersScreen());
    expect(find.text('Reintentar'), findsOneWidget);
    scheduler.fails = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('a test shows the draft with the picked picture', (tester) async {
    final picture = File(
      '${Directory.systemTemp.createTempSync('reminder_ui_').path}/p.png',
    )..writeAsBytesSync([0]);
    addTearDown(() => picture.parent.deleteSync(recursive: true));
    await pump(
      tester,
      ReminderEditScreen(pickImage: (_) async => picture.path),
    );
    await tester.enterText(find.byType(TextField).last, 'Respira');
    await tester.ensureVisible(find.text('Elegir de la galería'));
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
    expect(find.text('Quitar foto'), findsOneWidget);
    await tester.ensureVisible(find.text('Ver cómo se ve'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Ver cómo se ve'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect(notifications.shown, [('Life is so Good', 'Respira', picture.path)]);
    await tester.pumpAndSettle();
  });

  testWidgets('deleting asks first', (tester) async {
    add(const ReminderEntity(id: 'a', title: 'Agua', times: [480]));
    await pump(tester, const RemindersScreen());
    await tester.tap(find.text('Agua'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar recordatorio'));
    await tester.pumpAndSettle();
    expect(data.rows, isNotEmpty);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(data.rows, isEmpty);
    expect(find.text('Agua'), findsNothing);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    add(
      const ReminderEntity(
        id: 'a',
        title: 'Un título bastante largo para el espacio',
        message: 'Un mensaje largo que ocupa más de una línea en la tarjeta',
        times: [480, 720, 960, 1200],
      ),
    );
    await pump(tester, const RemindersScreen(), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('Un título'));
    await tester.pumpAndSettle();
    expect(find.byType(ReminderEditScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
