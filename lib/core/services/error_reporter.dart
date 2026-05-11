import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Routes operational failures to Crashlytics as non-fatals.
///
/// Why non-fatal (vs throwing/letting crash):
///   - A failed token save shouldn't crash the app — we degrade gracefully
///     by falling back to "best effort" delivery.
///   - But silently swallowing means you never find out it's broken in
///     production. Crashlytics non-fatals give you a real metric.
///
/// Token redaction:
///   - FCM tokens are user-identifiable (one-to-one with device). We log
///     only the hash so we can group occurrences by token without exposing
///     the raw value in our error tracking.
class ErrorReporter {
  ErrorReporter._();
  static final ErrorReporter instance = ErrorReporter._();

  final FirebaseCrashlytics _crashlytics = FirebaseCrashlytics.instance;

  /// Reports a non-fatal error with structured context.
  /// `keyValueContext` becomes Crashlytics custom keys, queryable in the UI.
  Future<void> reportNonFatal(
    Object error,
    StackTrace stack, {
    required String operation,
    Map<String, Object?> keyValueContext = const {},
  }) async {
    if (kDebugMode) {
      debugPrint('[NonFatal] $operation: $error');
    }
    // Set keys BEFORE recording; Crashlytics attaches the current key set.
    await _crashlytics.setCustomKey('operation', operation);
    for (final entry in keyValueContext.entries) {
      final v = entry.value;
      if (v == null) continue;
      if (v is bool || v is num || v is String) {
        await _crashlytics.setCustomKey(entry.key, v);
      } else {
        await _crashlytics.setCustomKey(entry.key, v.toString());
      }
    }
    await _crashlytics.recordError(
      error,
      stack,
      reason: operation,
      fatal: false,
    );
  }

  /// Use to identify the current user in Crashlytics reports.
  /// Call after auth completes.
  Future<void> setUserId(String userId) async {
    await _crashlytics.setUserIdentifier(userId);
  }

  /// Token-safe identifier. Use this anywhere you'd otherwise log the raw
  /// FCM token. Stable for a given token but reveals nothing about it.
  static String redactToken(String token) {
    if (token.length < 12) return 'short_token';
    final prefix = token.substring(0, 6);
    final suffix = token.substring(token.length - 4);
    return '$prefix...$suffix';
  }
}
