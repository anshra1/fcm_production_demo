import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';
import 'package:fcm_production_demo/features/topics/repository/token_repository.dart';

part 'fcm_bootstrap_event.dart';
part 'fcm_bootstrap_state.dart';

/// Owns the FCM bootstrap lifecycle:
/// 1. Gets the FCM token and saves it to Firestore.
/// 2. Listens for token refreshes and re-saves.
/// 3. Reflects permission state to the UI.
class FcmBootstrapBloc extends Bloc<FcmBootstrapEvent, FcmBootstrapState> {
  FcmBootstrapBloc({required TokenRepository tokenRepository})
      : _tokenRepository = tokenRepository,
        super(const FcmBootstrapInitial()) {
    on<AppStarted>(_onAppStarted);
    on<TokenRefreshed>(_onTokenRefreshed);
  }

  final TokenRepository _tokenRepository;
  StreamSubscription<String>? _tokenRefreshSub;

  Future<void> _onAppStarted(
    AppStarted event,
    Emitter<FcmBootstrapState> emit,
  ) async {
    emit(const FcmBootstrapLoading());

    // Check if permission was granted.
    final status = await FcmService.instance.getPermissionStatus();
    if (status == AuthorizationStatus.denied) {
      emit(const FcmPermissionDenied());
      return;
    }

    try {
      final token = await _tokenRepository.getToken();
      if (token == null) {
        emit(const FcmBootstrapError('Could not retrieve FCM token.'));
        return;
      }

      // Persist token to Firestore so our backend can target this device.
      await _tokenRepository.saveTokenToBackend(token, event.userId);

      emit(FcmBootstrapReady(token: token));

      // Watch for token rotation. FCM rotates tokens when:
      // - App is restored on a new device
      // - User clears app data
      // - Token expires (rare, 270 days on Android)
      _tokenRefreshSub?.cancel();
      _tokenRefreshSub = _tokenRepository.onTokenRefresh.listen((newToken) {
        add(TokenRefreshed(newToken));
      });
    } catch (e) {
      emit(FcmBootstrapError(e.toString()));
    }
  }

  Future<void> _onTokenRefreshed(
    TokenRefreshed event,
    Emitter<FcmBootstrapState> emit,
  ) async {
    // Save updated token. The old token doc remains (Cloud Function cleans up
    // invalid tokens on first failed send), so we just upsert the new one.
    if (state is FcmBootstrapReady) {
      final current = state as FcmBootstrapReady;
      await _tokenRepository.saveTokenToBackend(
          event.token, _extractUserIdFromState(current));
      emit(FcmBootstrapReady(token: event.token));
    }
  }

  // userId is not stored in the state for simplicity; in production it would
  // come from an AuthBloc or be injected at construction time.
  String _extractUserIdFromState(FcmBootstrapReady state) => 'anonymous';

  @override
  Future<void> close() {
    _tokenRefreshSub?.cancel();
    return super.close();
  }
}
