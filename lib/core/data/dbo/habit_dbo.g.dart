// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'habit_dbo.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class HabitDBOAdapter extends TypeAdapter<HabitDBO> {
  @override
  final typeId = 24;

  @override
  HabitDBO read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return HabitDBO(
      id: fields[0] as String,
      name: fields[1] as String?,
      iconKey: fields[2] as String,
      slots: (fields[3] as List).cast<String>(),
      order: (fields[4] as num).toInt(),
      startDay: fields[5] as String,
      removed: fields[6] == null ? false : fields[6] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, HabitDBO obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.iconKey)
      ..writeByte(3)
      ..write(obj.slots)
      ..writeByte(4)
      ..write(obj.order)
      ..writeByte(5)
      ..write(obj.startDay)
      ..writeByte(6)
      ..write(obj.removed);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitDBOAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HabitDBO _$HabitDBOFromJson(Map<String, dynamic> json) => HabitDBO(
  id: json['id'] as String,
  name: json['name'] as String?,
  iconKey: json['iconKey'] as String,
  slots: (json['slots'] as List<dynamic>).map((e) => e as String).toList(),
  order: (json['order'] as num).toInt(),
  startDay: json['startDay'] as String,
  removed: json['removed'] as bool? ?? false,
);

Map<String, dynamic> _$HabitDBOToJson(HabitDBO instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'iconKey': instance.iconKey,
  'slots': instance.slots,
  'order': instance.order,
  'startDay': instance.startDay,
  'removed': instance.removed,
};
