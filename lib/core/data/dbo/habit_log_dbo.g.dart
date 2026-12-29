// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'habit_log_dbo.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class HabitLogDBOAdapter extends TypeAdapter<HabitLogDBO> {
  @override
  final typeId = 25;

  @override
  HabitLogDBO read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return HabitLogDBO(
      habitId: fields[0] as String,
      day: fields[1] as String,
      doneSlots: (fields[2] as List).cast<String>(),
      plannedSlots: (fields[3] as List).cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, HabitLogDBO obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.habitId)
      ..writeByte(1)
      ..write(obj.day)
      ..writeByte(2)
      ..write(obj.doneSlots)
      ..writeByte(3)
      ..write(obj.plannedSlots);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitLogDBOAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HabitLogDBO _$HabitLogDBOFromJson(Map<String, dynamic> json) => HabitLogDBO(
  habitId: json['habitId'] as String,
  day: json['day'] as String,
  doneSlots: (json['doneSlots'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  plannedSlots: (json['plannedSlots'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
);

Map<String, dynamic> _$HabitLogDBOToJson(HabitLogDBO instance) =>
    <String, dynamic>{
      'habitId': instance.habitId,
      'day': instance.day,
      'doneSlots': instance.doneSlots,
      'plannedSlots': instance.plannedSlots,
    };
