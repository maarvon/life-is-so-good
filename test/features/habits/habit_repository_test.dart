import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:opennutritracker/core/data/data_source/config_data_source.dart';
import 'package:opennutritracker/core/data/data_source/custom_activity_template_data_source.dart';
import 'package:opennutritracker/core/data/data_source/custom_activity_template_dbo.dart';
import 'package:opennutritracker/core/data/data_source/custom_meal_data_source.dart';
import 'package:opennutritracker/core/data/data_source/favourite_meal_data_source.dart';
import 'package:opennutritracker/core/data/data_source/intake_data_source.dart';
import 'package:opennutritracker/core/data/data_source/recipe_data_source.dart';
import 'package:opennutritracker/core/data/data_source/tracked_day_data_source.dart';
import 'package:opennutritracker/core/data/data_source/user_activity_data_source.dart';
import 'package:opennutritracker/core/data/data_source/user_activity_dbo.dart';
import 'package:opennutritracker/core/data/data_source/weight_log_data_source.dart';
import 'package:opennutritracker/core/data/dbo/config_dbo.dart';
import 'package:opennutritracker/core/data/dbo/favourite_meal_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_dbo.dart';
import 'package:opennutritracker/core/data/dbo/habit_log_dbo.dart';
import 'package:opennutritracker/core/data/dbo/intake_dbo.dart';
import 'package:opennutritracker/core/data/dbo/meal_dbo.dart';
import 'package:opennutritracker/core/data/dbo/profile_dbo.dart';
import 'package:opennutritracker/core/data/dbo/recipe_dbo.dart';
import 'package:opennutritracker/core/data/dbo/reminder_dbo.dart';
import 'package:opennutritracker/core/data/dbo/tracked_day_dbo.dart';
import 'package:opennutritracker/core/data/dbo/weight_log_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/custom_activity_template_repository.dart';
import 'package:opennutritracker/core/data/repository/favourite_meal_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/data/repository/recipe_repository.dart';
import 'package:opennutritracker/core/data/repository/tracked_day_repository.dart';
import 'package:opennutritracker/core/data/repository/user_activity_repository.dart';
import 'package:opennutritracker/core/data/repository/weight_log_repository.dart';
import 'package:opennutritracker/core/utils/hive_db_provider.dart';
import 'package:opennutritracker/features/habits/data/data_source/habit_data_source.dart';
import 'package:opennutritracker/features/habits/data/repository/habit_repository.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/features/pantry/data/pantry_repository.dart';
import 'package:opennutritracker/features/reminders/data/data_source/reminder_data_source.dart';
import 'package:opennutritracker/features/reminders/data/repository/reminder_repository.dart';
import 'package:opennutritracker/features/reminders/domain/entity/reminder_entity.dart';
import 'package:opennutritracker/features/settings/domain/export_import_failure.dart';
import 'package:opennutritracker/features/settings/domain/usecase/export_data_usecase.dart';
import 'package:opennutritracker/features/settings/domain/usecase/import_data_usecase.dart';
import 'package:opennutritracker/features/steps/data/steps_repository.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../../helpers/fake_hive_db_provider.dart';
import '../../helpers/hive_test_setup.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

final class _PickedFile extends PlatformFile {
  _PickedFile(this.uri);

  @override
  String get name => 'backup.zip';

  @override
  final Uri uri;

  @override
  Never get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => null;

  @override
  Future<int> length() => File(path!).length();

  @override
  Future<Uint8List> readAsBytes() => File(path!).readAsBytes();

  @override
  Stream<Uint8List> readAsByteStream() => File(path!).openRead().cast();
}

const _files = (
  activity: 'user_activity.json',
  intake: 'user_intake.json',
  day: 'user_tracked_day.json',
  recipe: 'user_recipes.json',
  weight: 'weight_log.json',
  template: 'custom_activity_templates.json',
);

final _today = DateTime(2026, 3, 10);
final _yesterday = DateTime(2026, 3, 9);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late PathProviderPlatform originalPathProvider;
  var boxSet = 0;
  var imports = 0;

  setUpAll(registerHiveAdaptersOnce);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('habits_');
    Hive.init(temp.path);
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
  });

  tearDown(() async {
    PathProviderPlatform.instance = originalPathProvider;
    await Hive.close();
    await temp.delete(recursive: true);
  });

  /// One device: a full set of empty boxes.
  Future<FakeHiveDBProvider> device() async {
    final n = boxSet++;
    return FakeHiveDBProvider(
      configBox: await Hive.openBox<ConfigDBO>('config$n'),
      intakeBox: await Hive.openBox<IntakeDBO>('intake$n'),
      userActivityBox: await Hive.openBox<UserActivityDBO>('activity$n'),
      trackedDayBox: await Hive.openBox<TrackedDayDBO>('day$n'),
      customMealBox: await Hive.openBox<MealDBO>('meal$n'),
      recipeBox: await Hive.openBox<RecipeDBO>('recipe$n'),
      customActivityTemplateBox: await Hive.openBox<CustomActivityTemplateDBO>(
        'template$n',
      ),
      weightLogBox: await Hive.openBox<WeightLogDBO>('weight$n'),
      favouriteMealBox: await Hive.openBox<FavouriteMealDBO>('favourite$n'),
      profileBox: await Hive.openBox<ProfileDBO>('profile$n'),
      habitBox: await Hive.openBox<HabitDBO>('habit$n'),
      habitLogBox: await Hive.openBox<HabitLogDBO>('habitLog$n'),
      reminderBox: await Hive.openBox<ReminderDBO>('reminder$n'),
      pantryBox: await Hive.openBox<String>('pantry$n'),
      favouriteDishBox: await Hive.openBox<String>('favouriteDish$n'),
      stepsBox: await Hive.openBox<int>('steps$n'),
    );
  }

  StepsRepository stepsOf(HiveDBProvider db) =>
      StepsRepository(db, ConfigRepository(ConfigDataSource(db)));

  HabitRepository repositoryOf(HiveDBProvider db) =>
      HabitRepository(HabitDataSource(db));

  Future<void> toggle(
    HabitRepository repository,
    String id,
    HabitSlot slot, [
    DateTime? day,
  ]) => repository.toggleSlot(
    habitId: id,
    day: day ?? _today,
    slot: slot,
    today: _today,
  );

  Future<HabitEntity> load(HabitRepository repository, String id) async =>
      (await repository.loadHabits(_today)).firstWhere((h) => h.id == id);

  test('starts with the suggested habits and their times', () async {
    final habits = await repositoryOf(await device()).loadHabits(_today);
    expect(
      {for (final h in habits) h.id: h.slots},
      {
        'brush-teeth': {
          HabitSlot.morning,
          HabitSlot.afternoon,
          HabitSlot.evening,
        },
        'shower': {HabitSlot.anytime},
        'skincare': {HabitSlot.morning, HabitSlot.evening},
        'medication': {HabitSlot.morning, HabitSlot.evening},
      },
    );
    expect(habits.first.id, 'brush-teeth');
  });

  test('marks and unmarks a slot, today and on a past day', () async {
    final db = await device();
    final repository = repositoryOf(db);
    await repository.loadHabits(_today);
    await toggle(repository, 'skincare', HabitSlot.morning);
    await toggle(repository, 'skincare', HabitSlot.evening);
    await toggle(repository, 'skincare', HabitSlot.evening, _yesterday);
    var habit = await load(repository, 'skincare');
    expect(habit.ratioOn(_today, _today), 1);
    expect(habit.doneOn(_yesterday, _today), {HabitSlot.evening});

    await toggle(repository, 'skincare', HabitSlot.morning);
    await toggle(repository, 'skincare', HabitSlot.evening);
    habit = await load(repository, 'skincare');
    expect(habit.doneOn(_today, _today), isEmpty);
    expect(db.habitLogBox.length, 1, reason: 'an empty day leaves no row');
  });

  test('a slot the habit does not have is ignored', () async {
    final repository = repositoryOf(await device());
    await repository.loadHabits(_today);
    await toggle(repository, 'shower', HabitSlot.morning);
    expect((await load(repository, 'shower')).logs, isEmpty);
  });

  test('a removed suggested habit does not come back', () async {
    final db = await device();
    final repository = repositoryOf(db);
    await repository.loadHabits(_today);
    await toggle(repository, 'medication', HabitSlot.morning);
    await repository.deleteHabit('medication');
    final habits = await repository.loadHabits(_today);
    expect(habits.map((h) => h.id), isNot(contains('medication')));
    expect(db.habitLogBox, isEmpty);
  });

  test('habit boxes belong to a profile', () {
    expect(
      HiveDBProvider.perProfileBoxNames,
      containsAll([
        HiveDBProvider.habitBoxName,
        HiveDBProvider.habitLogBoxName,
      ]),
    );
  });

  group('backup', () {
    Future<Archive> export(FakeHiveDBProvider db, ExportFormat format) =>
        ExportDataUsecase(
          UserActivityRepository(UserActivityDataSource(db)),
          IntakeRepository(IntakeDataSource(db)),
          TrackedDayRepository(TrackedDayDataSource(db)),
          RecipeRepository(RecipeDataSource(db)),
          CustomMealDataSource(db),
          WeightLogRepository(WeightLogDataSource(db)),
          CustomActivityTemplateRepository(
            CustomActivityTemplateDataSource(db),
          ),
          ConfigRepository(ConfigDataSource(db)),
          FavouriteMealRepository(
            FavouriteMealDataSource(db),
            CustomMealDataSource(db),
            RecipeDataSource(db),
          ),
          habitRepository: repositoryOf(db),
          reminderRepository: ReminderRepository(ReminderDataSource(db)),
          pantryRepository: PantryRepository(db),
        stepsRepository: stepsOf(db),
        ).assembleArchive(
          format: format,
          userActivityJsonFileName: _files.activity,
          userIntakeJsonFileName: _files.intake,
          trackedDayJsonFileName: _files.day,
          recipeJsonFileName: _files.recipe,
          weightLogJsonFileName: _files.weight,
          customActivityTemplateJsonFileName: _files.template,
        );

    Future<bool> import(FakeHiveDBProvider db, Archive archive) {
      final zip = File('${temp.path}/backup.zip')
        ..writeAsBytesSync(ZipEncoder().encode(archive));
      return ImportDataUsecase(
        UserActivityRepository(UserActivityDataSource(db)),
        IntakeRepository(IntakeDataSource(db)),
        TrackedDayRepository(TrackedDayDataSource(db)),
        RecipeRepository(RecipeDataSource(db)),
        WeightLogRepository(WeightLogDataSource(db)),
        CustomActivityTemplateRepository(CustomActivityTemplateDataSource(db)),
        ConfigRepository(ConfigDataSource(db)),
        FavouriteMealRepository(
          FavouriteMealDataSource(db),
          CustomMealDataSource(db),
          RecipeDataSource(db),
        ),
        pickFile: () async => _PickedFile(zip.uri),
        habitRepository: repositoryOf(db),
        reminderRepository: ReminderRepository(ReminderDataSource(db)),
        pantryRepository: PantryRepository(db),
        stepsRepository: stepsOf(db),
        onRemindersImported: () async => imports++,
      ).importData(
        _files.activity,
        _files.intake,
        _files.day,
        _files.recipe,
        _files.weight,
        _files.template,
      );
    }

    test('restores habits and history on another device', () async {
      final source = await device();
      final repository = repositoryOf(source);
      await repository.loadHabits(_today);
      await repository.saveHabit(
        HabitEntity(
          id: 'own',
          name: 'Leer',
          iconKey: 'read',
          slots: const {HabitSlot.evening},
          order: repository.nextOrder(),
          startDay: _yesterday,
        ),
      );
      await toggle(repository, 'own', HabitSlot.evening);
      await toggle(repository, 'brush-teeth', HabitSlot.morning, _yesterday);

      final target = await device();
      final restored = repositoryOf(target);
      await restored.loadHabits(_today);
      expect(await import(target, await export(source, .json)), isTrue);
      expect(
        await restored.loadHabits(_today),
        await repository.loadHabits(_today),
      );
    });

    test('restores reminders with their picture and schedules them', () async {
      final source = await device();
      const slug = 'reminder_images/r-1.webp';
      final picture = File('${temp.path}/$slug');
      await picture.create(recursive: true);
      await picture.writeAsBytes([1, 2, 3]);
      const reminder = ReminderEntity(
        id: 'r',
        title: 'Hola',
        message: 'Respira',
        times: [480, 1320],
        imagePath: slug,
      );
      await ReminderRepository(ReminderDataSource(source)).save(reminder);
      final archive = await export(source, .json);
      await picture.delete();

      final target = await device();
      imports = 0;
      expect(await import(target, archive), isTrue);
      expect(ReminderRepository(ReminderDataSource(target)).getAll(), [
        reminder,
      ]);
      expect(await picture.readAsBytes(), [1, 2, 3]);
      expect(imports, 1);
    });

    test('restores the pantry and its starred dishes', () async {
      final source = await device();
      await PantryRepository(source).addItems(const [
        PantryItem(name: 'Huevo', amount: '6'),
        PantryItem(name: 'Arroz'),
      ]);
      await PantryRepository(source).addItems(const [
        PantryItem(name: 'huevo'),
        PantryItem(name: 'Arroz', amount: '1 kg'),
      ]);
      await PantryRepository(source).setFavouriteDish('x/a', favourite: true);

      final target = await device();
      expect(await import(target, await export(source, .json)), isTrue);
      final restored = PantryRepository(target);
      expect(restored.getItems(), const [
        PantryItem(name: 'Arroz', amount: '1 kg'),
        PantryItem(name: 'Huevo', amount: '6'),
      ]);
      expect(restored.getFavouriteDishes(), {'x/a'});

      await restored.removeItem(const PantryItem(name: 'huevo'));
      await restored.setFavouriteDish('x/a', favourite: false);
      expect(restored.getItems().single.name, 'Arroz');
      expect(restored.getFavouriteDishes(), isEmpty);
    });

    test('restores the steps of each day', () async {
      final source = await device();
      final day = DateTime.utc(2026, 6, 14);
      await stepsOf(source).setSteps(day, 6500);

      final target = await device();
      expect(await import(target, await export(source, .json)), isTrue);
      expect(await stepsOf(target).stepsOn(day), 6500);
    });

    test('a CSV export leaves habits out', () async {
      final db = await device();
      await repositoryOf(db).loadHabits(_today);
      final archive = await export(db, ExportFormat.csv);
      expect(archive.findFile(ExportDataUsecase.habitsJsonFileName), isNull);
    });

    test('a zip from before habits keeps the ones on the device', () async {
      final source = await device();
      final target = await device();
      final repository = repositoryOf(target);
      await repository.loadHabits(_today);
      await toggle(repository, 'shower', HabitSlot.anytime);
      final before = await repository.loadHabits(_today);
      final old = Archive();
      for (final file in (await export(source, .json)).files) {
        if (!file.name.startsWith('habit')) old.addFile(file);
      }
      expect(await import(target, old), isTrue);
      expect(await repository.loadHabits(_today), before);
    });

    test('a log with a day that is no date rejects the zip', () async {
      final db = await device();
      final archive = Archive();
      for (final file in (await export(db, .json)).files) {
        if (file.name != ExportDataUsecase.habitLogJsonFileName) {
          archive.addFile(file);
        }
      }
      final bytes = utf8.encode(
        jsonEncode([
          {
            'habitId': 'shower',
            'day': 'someday',
            'doneSlots': ['anytime'],
            'plannedSlots': ['anytime'],
          },
        ]),
      );
      archive.addFile(
        ArchiveFile(
          ExportDataUsecase.habitLogJsonFileName,
          bytes.length,
          bytes,
        ),
      );
      await expectLater(
        import(db, archive),
        throwsA(isA<ExportImportFailure>()),
      );
      expect(db.habitLogBox, isEmpty);
    });
  });
}
