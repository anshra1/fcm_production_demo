import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/core/constants/app_constants.dart';

/// Action ids — kept here so both the producer (notification builder)
/// and the consumer (tap handler) reference the same constants.
class NotificationActions {
  NotificationActions._();
  static const String markAsRead = 'mark_as_read';
  static const String reply = 'reply';
}

/// Emitted when an action button is tapped — distinct from a body tap.
class NotificationActionEvent {
  const NotificationActionEvent({
    required this.actionId,
    required this.payload,
    this.input,
  });
  final String actionId;
  final String? payload; // The route, same as a normal tap
  final String? input;   // Text from inline reply, if any
}

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance =
      LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // Emits the route when user taps a local notification body.
  final StreamController<String> _tapRouteController =
      StreamController<String>.broadcast();

  // Emits when an action button is tapped (Mark as read, Reply, etc.)
  final StreamController<NotificationActionEvent> _actionController =
      StreamController<NotificationActionEvent>.broadcast();

  Stream<String> get tapRouteStream => _tapRouteController.stream;
  Stream<NotificationActionEvent> get actionStream => _actionController.stream;

  Future<void> initialize() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false, // We handle permission via FCM service.
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onTap,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundTap,
    );

    await _createChannels();
  }

  Future<void> _createChannels() async {
    // Android notification channels control sound, importance, and DND behavior.
    // They must be created before any notification is shown.
    // Once created, users can only change channel settings from system settings.
    const defaultChannel = AndroidNotificationChannel(
      AppConstants.channelIdDefault,
      AppConstants.channelNameDefault,
      description: 'General app notifications',
      importance: Importance.defaultImportance,
    );

    const highPriorityChannel = AndroidNotificationChannel(
      AppConstants.channelIdHighPriority,
      AppConstants.channelNameHighPriority,
      description: 'Time-sensitive alerts',
      importance: Importance.high,
      enableVibration: true,
    );

    // Silent channel: no sound, no heads-up — used for data sync signals.
    const silentChannel = AndroidNotificationChannel(
      AppConstants.channelIdSilent,
      AppConstants.channelNameSilent,
      description: 'Background data sync — no user-visible alerts',
      importance: Importance.min,
      playSound: false,
      enableVibration: false,
      showBadge: false,
    );

    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.createNotificationChannel(defaultChannel);
    await androidPlugin?.createNotificationChannel(highPriorityChannel);
    await androidPlugin?.createNotificationChannel(silentChannel);
  }

  // ─────────────────────────────────────────────────────────
  // Show notifications
  // ─────────────────────────────────────────────────────────

  Future<void> show(PushMessage message) async {
    if (message.type == NotificationPayloadType.silent) {
      // Silent messages should never produce visible UI.
      return;
    }

    final hasActions = message.type == NotificationPayloadType.withActions;

    // Group notifications under a stable key so Android collapses them into
    // a single expandable summary card instead of N separate banners.
    // Threading the iOS equivalent uses `threadIdentifier`.
    const groupKey = 'fcm_inbox_group';

    final androidDetails = AndroidNotificationDetails(
      hasActions
          ? AppConstants.channelIdHighPriority
          : AppConstants.channelIdDefault,
      hasActions
          ? AppConstants.channelNameHighPriority
          : AppConstants.channelNameDefault,
      importance: Importance.high,
      priority: Priority.high,
      ticker: message.title,
      // BigPicture style for image messages.
      styleInformation: message.imageUrl != null
          ? const BigTextStyleInformation('')
          : null,
      groupKey: groupKey,
      // The first notification in a group is NOT the summary — it's a child.
      // The OS auto-creates the summary on Android 7+ when 2+ children exist
      // with the same groupKey.
      setAsGroupSummary: false,
      actions: hasActions
          ? <AndroidNotificationAction>[
              const AndroidNotificationAction(
                NotificationActions.markAsRead,
                'Mark as Read',
                showsUserInterface: false, // Don't bring app to foreground.
                cancelNotification: true,  // Dismiss after tap.
              ),
              const AndroidNotificationAction(
                NotificationActions.reply,
                'Reply',
                // Inline text input — Android shows a text field directly
                // in the notification shade. iOS equivalent requires a
                // Notification Content Extension (out of scope here).
                inputs: <AndroidNotificationActionInput>[
                  AndroidNotificationActionInput(
                    label: 'Type a reply…',
                    allowFreeFormInput: true,
                  ),
                ],
                showsUserInterface: false,
              ),
            ]
          : null,
    );

    const iosCategoryId = 'fcm_actions_category';
    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: hasActions ? iosCategoryId : null,
      // iOS groups notifications by threadIdentifier on the lock screen.
      threadIdentifier: groupKey,
      // Update the launcher icon badge count.
      // We pass the current unread count; LocalNotificationService doesn't
      // own that — the inbox bloc will call setBadgeCount on every state
      // change instead. This sets the per-notification delta.
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Use a stable int id derived from message id to avoid duplicates.
    final notifId = message.id.hashCode.abs() % 2147483647;

    // Pack messageId and route into the payload so action handlers can
    // identify which message the action targets. Format: "id|route".
    final payload = '${message.id}|${message.route ?? ''}';

    await _plugin.show(
      notifId,
      message.title,
      message.body,
      details,
      payload: payload,
    );
  }

  /// Splits the packed payload back into (messageId, route).
  static ({String messageId, String? route}) parsePayload(String? raw) {
    if (raw == null || raw.isEmpty) return (messageId: '', route: null);
    final parts = raw.split('|');
    return (
      messageId: parts[0],
      route: parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Tap handlers
  // ─────────────────────────────────────────────────────────

  void _onTap(NotificationResponse response) {
    // actionId is null when the user tapped the notification body itself,
    // and non-null when they tapped an action button.
    if (response.actionId != null) {
      _actionController.add(NotificationActionEvent(
        actionId: response.actionId!,
        payload: response.payload,
        input: response.input,
      ));
      return;
    }
    final parsed = parsePayload(response.payload);
    if (parsed.route != null) {
      _tapRouteController.add(parsed.route!);
    }
  }

  /// Cancels every notification we've shown. Use when the user opens the
  /// inbox — stale notifications in the shade after the user has "consumed"
  /// them is a common annoyance. Cancelling on iOS also clears the badge.
  ///
  /// Per-notification badge counts are set by the FCM payload itself
  /// (apns.badge). The server is responsible for tracking unread count
  /// per user; the client only clears it here on inbox-read.
  Future<void> cancelAll() => _plugin.cancelAll();

  void dispose() {
    _tapRouteController.close();
    _actionController.close();
  }
}

/// Must be top-level for background tap handling.
@pragma('vm:entry-point')
void _onBackgroundTap(NotificationResponse response) {
  debugPrint('[LocalNotif BG tap] payload=${response.payload}');
}
