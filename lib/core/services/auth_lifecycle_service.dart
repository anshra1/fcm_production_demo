import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/features/topics/repository/token_repository.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';

/// Wires Firebase Auth state changes to FCM token lifecycle.
///
/// Why this exists:
///   - Tokens in Firestore are keyed by userId. If userId changes (logout,
///     account switch, re-anon), the token doc must be migrated or the
///     server will keep delivering messages to the wrong account.
///   - On logout, the token MUST be deactivated server-side. Otherwise any
///     "send to user A" continues to reach the device after user A signs
///     out — a serious privacy bug.
///   - On a new sign-in, we re-save the token under the new uid so the
///     server can target the new user.
///
/// Lifecycle handling matrix:
///   anon → anon (same uid):       no-op
///   anon → real user (different): deactivate old, save new
///   real → null (sign out):       deactivate old, sign in anon, save new
///   real → real (account switch): deactivate old, save new
///
/// We deactivate (not delete) so analytics on token churn is preserved
/// and the doc-id remains a stable reference for audit logs.
class AuthLifecycleService {
  AuthLifecycleService({
    required FirebaseAuth auth,
    required TokenRepository tokenRepository,
  })  : _auth = auth,
        _tokenRepo = tokenRepository;

  final FirebaseAuth _auth;
  final TokenRepository _tokenRepo;

  StreamSubscription<User?>? _authSub;
  String? _activeUserId;
  String? _activeToken;

  /// Call once after splash bootstrap. Begins watching auth changes.
  void start({required String initialUserId, required String initialToken}) {
    _activeUserId = initialUserId;
    _activeToken = initialToken;
    _authSub ??= _auth.userChanges().listen(_onUserChanged);
  }

  /// Explicit logout. Use this from a UI Sign Out button — it produces a
  /// cleaner sequence than relying on userChanges() to fire post-signOut.
  Future<void> signOut() async {
    final token = _activeToken;
    final userId = _activeUserId;
    if (token != null && userId != null) {
      // Deactivate FIRST so a race during signOut doesn't leak messages
      // to the post-logout state.
      await _tokenRepo.deleteTokenFromBackend(token, userId);
    }
    await _auth.signOut();
    // userChanges() listener will then sign anon back in (handled below).
  }

  Future<void> _onUserChanged(User? user) async {
    final newUid = user?.uid;
    if (newUid == _activeUserId) return; // No-op transitions.

    final oldUid = _activeUserId;
    final oldToken = _activeToken;

    debugPrint('[AuthLifecycle] uid changed: $oldUid → $newUid');

    // Step 1: deactivate the old binding.
    if (oldToken != null && oldUid != null) {
      try {
        await _tokenRepo.deleteTokenFromBackend(oldToken, oldUid);
      } catch (_) {
        // delete is already best-effort + reported in repo layer.
      }
    }

    // Step 2: clear active state on sign-out. The auth screen will be
    // shown to the user; do NOT auto-anon-resignin (that would prevent
    // the user from ever truly signing out without re-prompting).
    if (newUid == null) {
      _activeUserId = null;
      _activeToken = null;
      return;
    }

    // Step 3: re-fetch the token (it doesn't change, but we must read once
    // post-uid-change to avoid using a stale cached value) and rebind.
    final freshToken = await FcmService.instance.getToken();
    if (freshToken == null) return;

    _activeUserId = newUid;
    _activeToken = freshToken;
    await _tokenRepo.saveTokenToBackend(freshToken, newUid);
  }

  void dispose() {
    _authSub?.cancel();
    _authSub = null;
  }
}
