import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/core/constants/app_constants.dart';
import 'hive_bootstrap.dart';

/// Top-level entry point invoked by FCM when a message arrives while the
/// app is in the background OR terminated. MUST be top-level + annotated
/// so the AOT compiler doesn't tree-shake it.
///
/// Critical isolate facts:
///   - This runs in a SEPARATE Dart isolate from the main UI.
///   - Singletons, BLoCs, GetIt — none of them are accessible.
///   - Plugin channels DO work, so Firebase + Hive + path_provider all
///     function, but each must be initialized fresh per isolate.
///   - The isolate is spawned on demand and torn down shortly after this
///     function returns. Don't start long-running work here.
///   - You have ~30s on Android, less on iOS, before the OS kills you.
///
/// What we do here:
///   1. Initialize Firebase (the SDK detects this and is cheap on no-op).
///   2. Initialize Hive in this isolate (separate VM = separate Hive).
///   3. Persist the message to the messages box.
///   4. Return — flutter_local_notifications is NOT shown here because
///      FCM's `notification` block already triggers the OS to display it.
///      Showing one ourselves would cause a duplicate notification UI.
///
/// What we deliberately DON'T do:
///   - Hit our backend (Firestore writes from background isolates work
///     but are flaky on iOS; defer to next foreground).
///   - Update analytics (same reason).
///   - Try to navigate (no UI in this isolate).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    final box = await HiveBootstrap.openMessagesBoxInBackground();
    final push = _toPushMessage(message);
    await box.put(push.id, push);

    if (kDebugMode) {
      debugPrint('[BG Handler] Persisted ${push.id} (${push.title})');
    }
  } catch (e, st) {
    // Background-isolate errors are easy to lose. Log loudly so they
    // surface during development.
    debugPrint('[BG Handler] FAILED: $e\n$st');
  }
}

PushMessage _toPushMessage(RemoteMessage message) {
  final type = _parseType(message.data[AppConstants.payloadType] as String?);
  return PushMessage(
    id: message.data[AppConstants.payloadMessageId] as String? ??
        message.messageId ??
        DateTime.now().millisecondsSinceEpoch.toString(),
    title: message.notification?.title ??
        message.data['title'] as String? ??
        '',
    body:
        message.notification?.body ?? message.data['body'] as String? ?? '',
    receivedAt: DateTime.now(),
    imageUrl: message.data[AppConstants.payloadImageUrl] as String?,
    route: message.data[AppConstants.payloadRoute] as String?,
    data: Map<String, dynamic>.from(message.data),
    type: type,
  );
}

NotificationPayloadType _parseType(String? type) {
  switch (type) {
    case 'image':
      return NotificationPayloadType.image;
    case 'silent':
      return NotificationPayloadType.silent;
    case 'actions':
      return NotificationPayloadType.withActions;
    default:
      return NotificationPayloadType.plain;
  }
}
