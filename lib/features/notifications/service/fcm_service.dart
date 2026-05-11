import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/core/constants/app_constants.dart';
import 'package:fcm_production_demo/core/services/analytics_service.dart';
import 'package:fcm_production_demo/core/services/background_handler.dart';
import 'package:fcm_production_demo/core/services/message_dedupe.dart';
import 'package:fcm_production_demo/core/services/pending_route.dart';

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // BLoCs subscribe to this stream to receive incoming messages.
  final StreamController<PushMessage> _messageController =
      StreamController<PushMessage>.broadcast();

  // BLoCs subscribe to this to handle notification taps (deep links).
  final StreamController<String> _tapRouteController =
      StreamController<String>.broadcast();

  Stream<PushMessage> get messageStream => _messageController.stream;
  Stream<String> get tapRouteStream => _tapRouteController.stream;

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    // 1. Register the background handler BEFORE any other FCM call.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // 2. Request permission (required on iOS, Android 13+).
    await _requestPermission();

    // 3. iOS foreground presentation: show banner + badge + sound even when
    //    app is open. On Android this is handled by flutter_local_notifications.
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // 4. Wire up the three message delivery paths.
    _listenForeground();
    _listenBackgroundTap();
    await _checkTerminatedTap();
  }

  // ─────────────────────────────────────────────────────────
  // Permission
  // ─────────────────────────────────────────────────────────

  Future<AuthorizationStatus> _requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      // Provisional on iOS: silent delivery without explicit user approval.
      provisional: false,
    );
    debugPrint('[FCM] Permission status: ${settings.authorizationStatus}');
    AnalyticsService.instance.logPermissionResolved(
        status: settings.authorizationStatus.name);
    return settings.authorizationStatus;
  }

  /// Re-request permission. Useful when user previously denied — on Android
  /// 13+ and iOS the system shows the prompt again only in specific cases;
  /// when not allowed, the caller should fall back to opening system settings.
  Future<AuthorizationStatus> rerequestPermission() => _requestPermission();

  Future<AuthorizationStatus> getPermissionStatus() async {
    final settings = await _messaging.getNotificationSettings();
    return settings.authorizationStatus;
  }

  // ─────────────────────────────────────────────────────────
  // Token
  // ─────────────────────────────────────────────────────────

  Future<String?> getToken() async {
    // On iOS, APNS token must be available before FCM token can be fetched.
    if (Platform.isIOS) {
      final apns = await _messaging.getAPNSToken();
      debugPrint('[FCM] APNS token: $apns');
    }
    final token = await _messaging.getToken();
    debugPrint('[FCM] FCM token: $token');
    return token;
  }

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  // ─────────────────────────────────────────────────────────
  // Message delivery paths
  // ─────────────────────────────────────────────────────────

  /// PATH 1 — App is OPEN (foreground).
  /// FCM delivers the message but does NOT show a notification UI automatically.
  /// We must show one via flutter_local_notifications (done in LocalNotificationService).
  void _listenForeground() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      debugPrint('[FCM Foreground] id=${message.messageId}');
      final push = _toPushMessage(message);
      // Skip duplicates: same id already processed (e.g., background isolate
      // got it first and it's now redelivered as we resume).
      if (await MessageDedupe.seenBefore(push.id)) {
        debugPrint('[FCM Foreground] dedupe skip ${push.id}');
        return;
      }
      _messageController.add(push);
      AnalyticsService.instance
          .logReceived(push, state: ReceiveState.foreground);
    });
  }

  /// PATH 2 — App is in BACKGROUND, user taps the notification.
  /// FCM has already shown the notification (from the `notification` block).
  /// This fires when the user taps it.
  void _listenBackgroundTap() {
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('[FCM BG Tap] id=${message.messageId}');
      final push = _toPushMessage(message);
      _messageController.add(push);
      _emitTapRoute(message);
      // Tap = open. Don't dedupe this one: receipt and open are distinct
      // events even if the same message id appears twice.
      AnalyticsService.instance
          .logReceived(push, state: ReceiveState.backgroundTap);
      AnalyticsService.instance.logOpened(push);
    });
  }

  /// PATH 3 — App was TERMINATED, user taps the notification to cold-start it.
  /// getInitialMessage() returns the message that launched the app, or null.
  /// Must be called AFTER Firebase.initializeApp().
  ///
  /// Special handling: at this moment go_router is not yet mounted, so we
  /// stash the route in PendingRoute. The splash screen consumes it after
  /// bootstrap completes.
  Future<void> _checkTerminatedTap() async {
    final message = await _messaging.getInitialMessage();
    if (message != null) {
      debugPrint('[FCM Terminated Tap] id=${message.messageId}');
      final push = _toPushMessage(message);
      _messageController.add(push);
      final route = message.data[AppConstants.payloadRoute] as String?;
      if (route != null && route.isNotEmpty) {
        PendingRoute.set(route);
      }
      AnalyticsService.instance
          .logReceived(push, state: ReceiveState.terminatedTap);
      AnalyticsService.instance.logOpened(push);
    }
  }

  void _emitTapRoute(RemoteMessage message) {
    final route = message.data[AppConstants.payloadRoute] as String?;
    if (route != null && route.isNotEmpty) {
      _tapRouteController.add(route);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Topics
  // ─────────────────────────────────────────────────────────

  Future<void> subscribeToTopic(String topic) async {
    await _messaging.subscribeToTopic(topic);
    debugPrint('[FCM] Subscribed to topic: $topic');
    AnalyticsService.instance.logTopicChanged(topic: topic, subscribed: true);
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    await _messaging.unsubscribeFromTopic(topic);
    debugPrint('[FCM] Unsubscribed from topic: $topic');
    AnalyticsService.instance.logTopicChanged(topic: topic, subscribed: false);
  }

  // ─────────────────────────────────────────────────────────
  // Converter
  // ─────────────────────────────────────────────────────────

  PushMessage _toPushMessage(RemoteMessage message) {
    final typeStr = message.data[AppConstants.payloadType] as String?;

    return PushMessage(
      // Prefer our own server-assigned id; fall back to FCM's messageId.
      id: message.data[AppConstants.payloadMessageId] as String? ??
          message.messageId ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: message.notification?.title ??
          message.data['title'] as String? ??
          '',
      body: message.notification?.body ??
          message.data['body'] as String? ??
          '',
      receivedAt: DateTime.now(),
      imageUrl: message.data[AppConstants.payloadImageUrl] as String?,
      route: message.data[AppConstants.payloadRoute] as String?,
      data: Map<String, dynamic>.from(message.data),
      type: _parseType(typeStr),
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

  void dispose() {
    _messageController.close();
    _tapRouteController.close();
  }
}
