import 'dart:async';
import 'dart:math';

import 'package:fcm_production_demo/core/services/error_reporter.dart';
import 'package:fcm_production_demo/features/topics/repository/token_repository.dart';
import 'package:fcm_production_demo/features/notifications/datasource/fcm_remote_datasource.dart';
import 'package:fcm_production_demo/features/topics/datasource/token_backend_datasource.dart';

class TokenRepositoryImpl implements TokenRepository {
  TokenRepositoryImpl({
    required FcmRemoteDataSource fcmDataSource,
    required TokenBackendDataSource backendDataSource,
  })  : _fcm = fcmDataSource,
        _backend = backendDataSource;

  final FcmRemoteDataSource _fcm;
  final TokenBackendDataSource _backend;

  @override
  Future<String?> getToken() => _fcm.getToken();

  @override
  Future<void> saveTokenToBackend(String token, String userId) async {
    // Token save is the most critical operation in the bootstrap flow:
    // if it fails silently, the device becomes invisible to the backend
    // forever (until next token rotation). We retry with exponential
    // backoff, then escalate to Crashlytics on permanent failure.
    await _withRetry(
      operation: 'save_token',
      tokenForContext: token,
      userId: userId,
      action: () => _backend.saveToken(token, userId),
    );
  }

  @override
  Future<void> deleteTokenFromBackend(String token, String userId) async {
    // Best-effort delete on logout. We don't retry hard here because the
    // server-side cleanup function will catch leftover tokens on the next
    // failed send. Still log to Crashlytics for visibility.
    try {
      await _backend.deleteToken(token, userId);
    } catch (e, st) {
      await ErrorReporter.instance.reportNonFatal(
        e,
        st,
        operation: 'delete_token',
        keyValueContext: {
          'token_redacted': ErrorReporter.redactToken(token),
          'user_id': userId,
        },
      );
    }
  }

  @override
  Stream<String> get onTokenRefresh => _fcm.onTokenRefresh;

  /// Retries `action` with exponential backoff + jitter.
  /// Backoff schedule: ~500ms, ~1s, ~2s, ~4s. Total ceiling ~7s before giving up.
  Future<void> _withRetry({
    required String operation,
    required String tokenForContext,
    required String userId,
    required Future<void> Function() action,
    int maxAttempts = 4,
  }) async {
    final rng = Random();
    Object? lastError;
    StackTrace? lastStack;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        await action();
        return;
      } catch (e, st) {
        lastError = e;
        lastStack = st;
        if (attempt + 1 == maxAttempts) break;
        // 500ms * 2^attempt ± 25% jitter
        final base = 500 * (1 << attempt);
        final jitter = rng.nextInt((base * 0.5).floor() + 1) - (base * 0.25);
        await Future<void>.delayed(
          Duration(milliseconds: (base + jitter).round()),
        );
      }
    }
    await ErrorReporter.instance.reportNonFatal(
      lastError ?? Exception('Unknown failure'),
      lastStack ?? StackTrace.current,
      operation: operation,
      keyValueContext: {
        'token_redacted': ErrorReporter.redactToken(tokenForContext),
        'user_id': userId,
        'attempts': maxAttempts,
      },
    );
  }
}
