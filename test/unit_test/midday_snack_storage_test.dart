import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:opennutritracker/core/data/dbo/intake_type_dbo.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';

class _OneByte extends Fake implements BinaryWriter, BinaryReader {
  int? byte;

  @override
  void writeByte(int byte) => this.byte = byte;

  @override
  int readByte() => byte!;
}

void main() {
  test('the meal numbers already on disk keep their meaning', () {
    const stored = [
      IntakeTypeDBO.breakfast,
      IntakeTypeDBO.lunch,
      IntakeTypeDBO.dinner,
      IntakeTypeDBO.snack,
      IntakeTypeDBO.middaySnack,
    ];
    for (final (number, type) in stored.indexed) {
      final disk = _OneByte();
      IntakeTypeDBOAdapter().write(disk, type);
      expect(disk.byte, number);
      expect(IntakeTypeDBOAdapter().read(disk), type);
    }
  });

  test('every meal survives the trip to storage and back', () {
    for (final type in IntakeTypeEntity.values) {
      expect(
        IntakeTypeEntity.fromIntakeTypeDBO(
          IntakeTypeDBO.fromIntakeTypeEntity(type),
        ),
        type,
      );
    }
  });

  test('the two snacks share the snack target', () {
    const shares = ConfigEntity.defaultMealKcalSharesPct;
    expect(shares[ConfigEntity.mealKeySnack], 10);
    const config = ConfigEntity(true, true, false, AppThemeEntity.system);
    expect(config.targetKcalPerSnack(2000), 100);
  });
}
