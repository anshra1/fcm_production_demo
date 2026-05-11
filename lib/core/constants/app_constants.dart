class AppConstants {
  AppConstants._();

  // Notification channel IDs (Android)
  static const String channelIdDefault = 'fcm_default_channel';
  static const String channelIdHighPriority = 'fcm_high_priority_channel';
  static const String channelIdSilent = 'fcm_silent_channel';

  // Notification channel names
  static const String channelNameDefault = 'General Notifications';
  static const String channelNameHighPriority = 'Urgent Alerts';
  static const String channelNameSilent = 'Background Sync';

  // Hive box names
  static const String boxMessages = 'messages_box';
  static const String boxToken = 'token_box';
  static const String boxTopics = 'topics_box';

  // Firestore collections
  static const String collectionTokens = 'device_tokens';
  static const String collectionNotifications = 'notifications';

  // FCM topics
  static const String topicGeneral = 'general';
  static const String topicNews = 'news';
  static const String topicPromo = 'promotions';

  // Payload data keys
  static const String payloadRoute = 'route';
  static const String payloadType = 'type';
  static const String payloadImageUrl = 'image_url';
  static const String payloadMessageId = 'message_id';
}
