import 'package:hive_ce_flutter/hive_flutter.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';

/// FCM provides at-least-once delivery. The same message CAN arrive twice:
///   - Once via background handler (terminated state)
///   - Again via onMessage when app is resumed
///   - Or twice through FCM retries on transient network blips
///
/// Hive's natural keying (put with same key overwrites) handles dedupe
/// for inbox storage. But we ALSO want to skip side-effects (analytics
/// events, local notification re-display, backend ack-back) on duplicates.
///
/// This service maintains a small ring buffer of recently-seen ids. We use
/// Hive (not in-memory) because the background isolate populates the
/// inbox box, and the foreground isolate must skip those same ids when
/// the foreground delivery arrives.
class MessageDedupe {
  MessageDedupe._();

  static const _capacity = 200;
  static const _seenKey = '__seen_ids__';

  /// Returns true if `id` was already seen, false if this is the first time.
  /// Always records the id (even when first-seen).
  static Future<bool> seenBefore(String id) async {
    if (id.isEmpty) return false;
    final box = await _box();
    final raw = box.get(_seenKey);
    final seen = raw is List ? List<String>.from(raw) : <String>[];
    if (seen.contains(id)) return true;
    seen.add(id);
    if (seen.length > _capacity) {
      seen.removeRange(0, seen.length - _capacity);
    }
    await box.put(_seenKey, seen);
    return false;
  }

  static Future<Box<dynamic>> _box() async {
    if (Hive.isBoxOpen(AppConstants.boxMessages)) {
      return Hive.box<dynamic>(AppConstants.boxMessages);
    }
    // Background isolate path — Hive may not yet be initialized here.
    await Hive.initFlutter();
    return Hive.openBox<dynamic>(AppConstants.boxMessages);
  }
}
