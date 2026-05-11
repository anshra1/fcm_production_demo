import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

/// Centralized notification analytics.
///
/// Why a typed wrapper over FirebaseAnalytics directly:
///   - Event names and param keys are referenced from many call sites.
///     A typo silently routes data to a phantom event with no errors.
///   - Some Firebase events ("notification_open") are reserved/auto-logged;
///     using our own namespace ("fcm_*") avoids collisions with the SDK's
///     auto-logged events when running on iOS with content-extensions.
///   - Lets us add side-effects (debug logging, redaction) in one place.
///
/// What we track:
///   - fcm_received: a message arrived in any state. Param `state`
///     identifies which (foreground/background/terminated). This is the
///     denominator for delivery-rate analysis.
///   - fcm_opened: user actively opened the app via the notification.
///     Distinct from received — the gap between these is your tap-rate.
///   - fcm_action: user tapped an action button (mark-read / reply).
///   - fcm_permission_resolved: permission prompt outcome. Critical for
///     understanding what % of users you can ever reach.
///   - fcm_topic_subscribed / unsubscribed: topic engagement.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  Future<void> logReceived(
    PushMessage message, {
    required ReceiveState state,
  }) async {
    await _log('fcm_received', {
      'state': state.name,
      'type': message.type.name,
      'has_image': message.imageUrl != null,
      'has_route': message.route != null,
      'message_id': message.id,
    });
  }

  Future<void> logOpened(PushMessage message) async {
    await _log('fcm_opened', {
      'type': message.type.name,
      'message_id': message.id,
      // Hours between receipt and open — useful to understand stickiness.
      'open_latency_minutes':
          DateTime.now().difference(message.receivedAt).inMinutes,
    });
  }

  Future<void> logAction({
    required String actionId,
    required String messageId,
  }) async {
    await _log('fcm_action', {
      'action_id': actionId,
      'message_id': messageId,
    });
  }

  Future<void> logPermissionResolved({required String status}) async {
    await _log('fcm_permission_resolved', {'status': status});
  }

  Future<void> logTopicChanged({
    required String topic,
    required bool subscribed,
  }) async {
    await _log(
        subscribed ? 'fcm_topic_subscribed' : 'fcm_topic_unsubscribed',
        {'topic': topic});
  }

  Future<void> _log(String name, Map<String, Object?> params) async {
    // Firebase Analytics rejects null values and non-primitive types.
    final clean = <String, Object>{};
    for (final entry in params.entries) {
      final v = entry.value;
      if (v == null) continue;
      if (v is bool) {
        clean[entry.key] = v ? 1 : 0;
      } else if (v is num || v is String) {
        clean[entry.key] = v;
      } else {
        clean[entry.key] = v.toString();
      }
    }
    if (kDebugMode) {
      debugPrint('[Analytics] $name $clean');
    }
    await _analytics.logEvent(name: name, parameters: clean);
  }
}

enum ReceiveState { foreground, backgroundTap, terminatedTap }
