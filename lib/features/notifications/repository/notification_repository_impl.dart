import 'dart:async';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/features/notifications/repository/notification_repository.dart';
import 'package:fcm_production_demo/features/notifications/datasource/fcm_remote_datasource.dart';
import 'package:fcm_production_demo/features/notifications/datasource/local_notification_datasource.dart';
import 'package:fcm_production_demo/features/notifications/datasource/notification_local_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl({
    required FcmRemoteDataSource fcmDataSource,
    required LocalNotificationDataSource localNotifDataSource,
    required NotificationLocalDataSource localDataSource,
  })  : _fcm = fcmDataSource,
        _localNotif = localNotifDataSource,
        _local = localDataSource {
    // When a foreground message arrives, also show a local notification.
    _fcm.messageStream.listen((message) {
      if (message.type != NotificationPayloadType.silent) {
        _localNotif.show(message);
      }
    });
  }

  final FcmRemoteDataSource _fcm;
  final LocalNotificationDataSource _localNotif;
  final NotificationLocalDataSource _local;

  @override
  Stream<PushMessage> get messageStream => _fcm.messageStream;

  @override
  Future<List<PushMessage>> getCachedMessages() => _local.getMessages();

  @override
  Future<void> cacheMessage(PushMessage message) =>
      _local.saveMessage(message);

  @override
  Future<void> markAsRead(String messageId) async {
    final messages = await _local.getMessages();
    final message = messages.firstWhere((m) => m.id == messageId);
    await _local.updateMessage(
        message.copyWith(status: MessageStatus.read));
  }

  @override
  Future<void> deleteMessage(String messageId) =>
      _local.deleteMessage(messageId);

  @override
  Future<void> clearAll() => _local.clearAll();

  @override
  Future<List<PushMessage>> refreshFromStore() =>
      _local.drainPendingFromBackground();
}
