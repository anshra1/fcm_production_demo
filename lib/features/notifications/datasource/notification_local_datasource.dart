import 'package:hive_ce/hive.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';
import 'package:fcm_production_demo/core/services/hive_bootstrap.dart';
import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

abstract class NotificationLocalDataSource {
  Future<List<PushMessage>> getMessages();
  Future<void> saveMessage(PushMessage message);
  Future<void> updateMessage(PushMessage message);
  Future<void> deleteMessage(String id);
  Future<void> clearAll();

  /// Drains messages persisted by the background isolate while the app
  /// was terminated/backgrounded. Called by the inbox BLoC on resume.
  /// Returns the list of newly-merged messages so they can be added to
  /// the live UI state.
  Future<List<PushMessage>> drainPendingFromBackground();
}

class NotificationLocalDataSourceImpl implements NotificationLocalDataSource {
  /// We index messages in the box by their id, which gives us O(1)
  /// dedupe on save (FCM is at-least-once — duplicate deliveries DO happen).
  /// The box is keyed: {messageId -> PushMessage}.

  Box<dynamic> get _box => Hive.box<dynamic>(AppConstants.boxMessages);

  @override
  Future<List<PushMessage>> getMessages() async {
    if (!Hive.isBoxOpen(AppConstants.boxMessages)) {
      await HiveBootstrap.initInMainIsolate();
    }
    final messages = _box.values.whereType<PushMessage>().toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return messages;
  }

  @override
  Future<void> saveMessage(PushMessage message) async {
    // put() with the same key overwrites — natural dedupe.
    await _box.put(message.id, message);
  }

  @override
  Future<void> updateMessage(PushMessage message) async {
    await _box.put(message.id, message);
  }

  @override
  Future<void> deleteMessage(String id) async {
    await _box.delete(id);
  }

  @override
  Future<void> clearAll() async {
    await _box.clear();
  }

  @override
  Future<List<PushMessage>> drainPendingFromBackground() async {
    // The background isolate writes to the same box but cannot signal the
    // BLoC directly (no shared streams across isolates). We rely on the
    // BLoC re-reading the box on resume — this method simply returns the
    // current snapshot, since the box IS the shared state.
    //
    // The "pending" semantics matter when implementing diffs: we mark the
    // last-known message id from the foreground isolate, then on resume
    // return everything received after that id. That's an optimization;
    // for now we return all messages and let the BLoC merge.
    return getMessages();
  }
}
