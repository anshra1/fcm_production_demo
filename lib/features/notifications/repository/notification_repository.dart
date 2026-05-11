import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

abstract class NotificationRepository {
  /// Stream of messages received in all app states after bootstrap
  Stream<PushMessage> get messageStream;

  Future<List<PushMessage>> getCachedMessages();
  Future<void> cacheMessage(PushMessage message);
  Future<void> markAsRead(String messageId);
  Future<void> deleteMessage(String messageId);
  Future<void> clearAll();

  /// Re-reads the local store. Called on app resume so messages persisted
  /// by the background isolate while the app was off-screen show up in
  /// the inbox without needing the user to receive a foreground message.
  Future<List<PushMessage>> refreshFromStore();
}
