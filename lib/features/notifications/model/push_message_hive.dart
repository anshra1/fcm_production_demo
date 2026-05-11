import 'package:hive_ce/hive.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

/// Hand-written TypeAdapters for PushMessage and its enums.
///
/// We avoid hive_ce_generator + build_runner to keep the build pipeline
/// simple. The trade-off: adding a new field requires bumping the adapter
/// version and writing migration code. For an inbox cache that's acceptable
/// — the data is regenerable from FCM, so we can always discard on schema
/// mismatch instead of migrating.
///
/// Type IDs (must be globally unique within the app):
///  0 — PushMessage
///  1 — MessageStatus
///  2 — NotificationPayloadType

class PushMessageAdapter extends TypeAdapter<PushMessage> {
  @override
  final int typeId = 0;

  @override
  PushMessage read(BinaryReader reader) {
    final fieldCount = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return PushMessage(
      id: fields[0] as String,
      title: fields[1] as String,
      body: fields[2] as String,
      receivedAt: fields[3] as DateTime,
      imageUrl: fields[4] as String?,
      route: fields[5] as String?,
      data: Map<String, dynamic>.from(fields[6] as Map? ?? {}),
      status: fields[7] as MessageStatus? ?? MessageStatus.unread,
      type: fields[8] as NotificationPayloadType? ??
          NotificationPayloadType.plain,
    );
  }

  @override
  void write(BinaryWriter writer, PushMessage obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.body)
      ..writeByte(3)
      ..write(obj.receivedAt)
      ..writeByte(4)
      ..write(obj.imageUrl)
      ..writeByte(5)
      ..write(obj.route)
      ..writeByte(6)
      ..write(obj.data)
      ..writeByte(7)
      ..write(obj.status)
      ..writeByte(8)
      ..write(obj.type);
  }
}

class MessageStatusAdapter extends TypeAdapter<MessageStatus> {
  @override
  final int typeId = 1;

  @override
  MessageStatus read(BinaryReader reader) {
    final index = reader.readByte();
    return index < MessageStatus.values.length
        ? MessageStatus.values[index]
        : MessageStatus.unread;
  }

  @override
  void write(BinaryWriter writer, MessageStatus obj) {
    writer.writeByte(obj.index);
  }
}

class NotificationPayloadTypeAdapter
    extends TypeAdapter<NotificationPayloadType> {
  @override
  final int typeId = 2;

  @override
  NotificationPayloadType read(BinaryReader reader) {
    final index = reader.readByte();
    return index < NotificationPayloadType.values.length
        ? NotificationPayloadType.values[index]
        : NotificationPayloadType.plain;
  }

  @override
  void write(BinaryWriter writer, NotificationPayloadType obj) {
    writer.writeByte(obj.index);
  }
}
