import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'auth_event.dart';
part 'auth_state.dart';

/// Maps FirebaseAuth into a typed state stream.
///
/// Anonymous users are treated as "unauthenticated" from the app's POV —
/// they can use the app, but the auth screen prompts them to upgrade.
/// This is the standard pattern for "anonymous-first then upgrade" apps:
/// the user is never blocked, just nudged.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required FirebaseAuth auth})
      : _auth = auth,
        super(const AuthInitial()) {
    on<AuthSignUpRequested>(_onSignUp);
    on<AuthSignInRequested>(_onSignIn);
    on<AuthLinkAnonymousRequested>(_onLinkAnonymous);
    on<AuthUserChanged>(_onUserChanged);

    _userSub = _auth.userChanges().listen((u) => add(AuthUserChanged(u)));
  }

  final FirebaseAuth _auth;
  StreamSubscription<User?>? _userSub;

  Future<void> _onSignUp(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      // If currently anonymous, link the credential to preserve the uid +
      // any data tied to it (Firestore-stored token entries, inbox docs).
      // This is THE production pattern for anon→permanent upgrades.
      final current = _auth.currentUser;
      if (current != null && current.isAnonymous) {
        final credential = EmailAuthProvider.credential(
          email: event.email,
          password: event.password,
        );
        await current.linkWithCredential(credential);
      } else {
        await _auth.createUserWithEmailAndPassword(
          email: event.email,
          password: event.password,
        );
      }
    } on FirebaseAuthException catch (e) {
      emit(AuthFailure(_friendlyMessage(e)));
    }
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _auth.signInWithEmailAndPassword(
        email: event.email,
        password: event.password,
      );
    } on FirebaseAuthException catch (e) {
      emit(AuthFailure(_friendlyMessage(e)));
    }
  }

  Future<void> _onLinkAnonymous(
    AuthLinkAnonymousRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (_auth.currentUser == null) {
      await _auth.signInAnonymously();
    }
  }

  void _onUserChanged(AuthUserChanged event, Emitter<AuthState> emit) {
    final user = event.user;
    if (user == null) {
      emit(const AuthUnauthenticated());
    } else if (user.isAnonymous) {
      emit(AuthAnonymous(uid: user.uid));
    } else {
      emit(AuthAuthenticated(uid: user.uid, email: user.email ?? ''));
    }
  }

  String _friendlyMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email is already registered. Try signing in instead.';
      case 'invalid-email':
        return 'Email address is malformed.';
      case 'weak-password':
        return 'Password is too weak (use at least 6 characters).';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'too-many-requests':
        return 'Too many attempts. Try again in a few minutes.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  @override
  Future<void> close() {
    _userSub?.cancel();
    return super.close();
  }
}
