// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reminder_dbo.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ReminderDBOAdapter extends TypeAdapter<ReminderDBO> {
  @override
  final typeId = 26;

  @override
  ReminderDBO read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ReminderDBO(
      id: fields[0] as String,
      title: fields[1] as String?,
      message: fields[2] as String?,
      times: (fields[3] as List).cast<int>(),
      imagePath: fields[4] as String?,
      enabled: fields[5] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, ReminderDBO obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.message)
      ..writeByte(3)
      ..write(obj.times)
      ..writeByte(4)
      ..write(obj.imagePath)
      ..writeByte(5)
      ..write(obj.enabled);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderDBOAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReminderDBO _$ReminderDBOFromJson(Map<String, dynamic> json) => ReminderDBO(
  id: json['id'] as String,
  title: json['title'] as String?,
  message: json['message'] as String?,
  times: (json['times'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
  imagePath: json['imagePath'] as String?,
  enabled: json['enabled'] as bool,
);

Map<String, dynamic> _$ReminderDBOToJson(ReminderDBO instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'message': instance.message,
      'times': instance.times,
      'imagePath': instance.imagePath,
      'enabled': instance.enabled,
    };
