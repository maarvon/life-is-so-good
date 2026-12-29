import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:opennutritracker/core/data/data_source/config_data_source.dart';
import 'package:opennutritracker/core/data/dbo/config_dbo.dart';
import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/utils/daily_reminder_scheduler.dart';
import 'package:opennutritracker/core/utils/notification_service.dart';
import 'package:opennutritracker/features/reminders/data/data_source/reminder_data_source.dart';
import 'package:opennutritracker/features/reminders/data/repository/reminder_repository.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/reminders/domain/reminder_scheduler.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../../helpers/fake_hive_db_provider.dart';
import '../../helpers/fake_notification_platform.dart';
import '../../helpers/hive_test_setup.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = FakeNotificationPlatform();
  late Directory temp;
  late PathProviderPlatform originalPathProvider;
  late ConfigRepository config;
  late ReminderRepository repository;
  late ReminderScheduler scheduler;

  setUpAll(registerHiveAdaptersOnce);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('reminders_');
    Hive.init(temp.path);
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
    platform.pending.clear();
    platform.install();
    final db = FakeHiveDBProvider(
      configBox: await Hive.openBox<ConfigDBO>('config'),
      reminderBox: await Hive.openBox<ReminderDBO>('reminders'),
    );
    config = ConfigRepository(ConfigDataSource(db));
    repository = ReminderRepository(ReminderDataSource(db));
    final notifications = NotificationService();
    scheduler = ReminderScheduler(
      repository,
      config,
      DailyReminderScheduler(config, notifications),
      notifications,
    );
    await scheduler.setLocale(const Locale('es'));
  });

  tearDown(() async {
    platform.uninstall();
    PathProviderPlatform.instance = originalPathProvider;
    await Hive.close();
    await temp.delete(recursive: true);
  });

  /// `HH:mm title` of everything that would ring, in order.
  List<String> ringing() => [
    for (final call in platform.pending.values)
      '${'${call['scheduledDateTime']}'.substring(11, 16)} ${call['title']}',
  ]..sort();

  Map<Object?, Object?> android(Map<Object?, Object?> call) =>
      call['platformSpecifics']! as Map<Object?, Object?>;

  test('rings each reminder at each of its times', () async {
    await repository.save(
      const ReminderEntity(id: 'a', title: 'Agua', times: [540, 900, 1260]),
    );
    await repository.save(
      const ReminderEntity(id: 'b', title: 'Pausa', times: [900]),
    );
    await repository.save(
      const ReminderEntity(id: 'c', title: 'Off', times: [60], enabled: false),
    );
    await scheduler.sync();
    expect(ringing(), [
      '09:00 Agua',
      '15:00 Agua',
      '15:00 Pausa',
      '21:00 Agua',
    ]);
  });

  test('follows edits and deletions, leaving other notifications', () async {
    platform.pending[1] = {'id': 1, 'title': 'fasting'};
    await repository.save(
      const ReminderEntity(id: 'a', title: 'Agua', times: [540, 900]),
    );
    await scheduler.sync();
    await repository.save(
      const ReminderEntity(id: 'a', title: 'Té', times: [900]),
    );
    await scheduler.sync();
    expect(platform.pending.remove(1), isNotNull);
    expect(ringing(), ['15:00 Té']);
    platform.pending[1] = {'id': 1, 'title': 'fasting'};
    await repository.delete('a');
    await scheduler.sync();
    expect(platform.pending.keys, [1]);
  });

  test('shows the picture while its file exists', () async {
    final file = File('${temp.path}/reminder_images/a-1.webp');
    await file.create(recursive: true);
    await repository.save(
      const ReminderEntity(
        id: 'a',
        title: 'Agua',
        times: [540],
        imagePath: 'reminder_images/a-1.webp',
      ),
    );
    await scheduler.sync();
    var details = android(platform.pending.values.single);
    expect((details['styleInformation']! as Map)['bigPicture'], file.path);

    await file.delete();
    await scheduler.sync();
    details = android(platform.pending.values.single);
    expect((details['styleInformation']! as Map)['bigPicture'], isNull);
  });

  test('the earlier daily reminder becomes an editable one', () async {
    await config.setNotificationTime(20, 30);
    await config.setNotificationsEnabled(true);
    platform.pending[0] = {'id': 0, 'title': 'old'};
    await scheduler.sync();
    expect(platform.pending.containsKey(0), isFalse);
    expect(ringing(), ['20:30 Life is so Good']);
    expect(platform.pending.values.single['body'], contains('comidas'));
    expect((await config.getConfig()).notificationsEnabled, isFalse);

    await scheduler.setLocale(const Locale('en'));
    expect(platform.pending.values.single['body'], isNot(contains('comidas')));
  });

  test('one that fails does not stop the others', () async {
    await repository.save(
      const ReminderEntity(id: 'a', title: 'Agua', times: [540, 900]),
    );
    platform.failNextSchedule = true;
    await expectLater(scheduler.sync(), throwsA(anything));
    expect(platform.pending, hasLength(1));
    await scheduler.sync();
    expect(platform.pending, hasLength(2));
  });

  test('times are ordered, unique and within a day', () {
    expect(ReminderEntity.normalizeTimes([900, 60, 900, -1, 1440]), [60, 900]);
  });
}
