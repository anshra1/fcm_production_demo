import 'package:hive_ce_flutter/hive_flutter.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message_hive.dart';
import 'package:fcm_production_demo/core/constants/app_constants.dart';

/// Idempotent Hive initializer. Safe to call from both:
///  1. The main isolate during app startup
///  2. The FCM background isolate (which is a SEPARATE Dart VM —
///     all state from the main isolate is invisible to it).
///
/// This is the lynchpin that lets background handlers persist messages.
/// Without it, the background handler would have no way to write to the
/// same database the inbox BLoC reads from.
class HiveBootstrap {
  HiveBootstrap._();

  static bool _adaptersRegistered = false;

  /// Call from main(). Initializes Hive's path and opens the messages box.
  static Future<void> initInMainIsolate() async {
    await Hive.initFlutter();
    _registerAdapters();
    if (!Hive.isBoxOpen(AppConstants.boxMessages)) {
      await Hive.openBox<dynamic>(AppConstants.boxMessages);
    }
  }

  /// Call from the background isolate before any box access.
  ///
  /// Hive.initFlutter relies on path_provider, which DOES work in
  /// background isolates as long as the platform channels are reachable.
  /// We open the box fresh here — boxes opened in another isolate are
  /// not visible to this one.
  static Future<Box<dynamic>> openMessagesBoxInBackground() async {
    await Hive.initFlutter();
    _registerAdapters();
    if (Hive.isBoxOpen(AppConstants.boxMessages)) {
      return Hive.box<dynamic>(AppConstants.boxMessages);
    }
    return Hive.openBox<dynamic>(AppConstants.boxMessages);
  }

  static void _registerAdapters() {
    if (_adaptersRegistered) return;
    // isAdapterRegistered handles the "called twice in one isolate" case;
    // the boolean handles repeated calls inside the same isolate cheaply.
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PushMessageAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(MessageStatusAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(NotificationPayloadTypeAdapter());
    }
    _adaptersRegistered = true;
  }
}
