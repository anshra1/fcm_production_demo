part of 'auth_bloc.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthAnonymous extends AuthState {
  const AuthAnonymous({required this.uid});
  final String uid;

  @override
  List<Object> get props => [uid];
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated({required this.uid, required this.email});
  final String uid;
  final String email;

  @override
  List<Object> get props => [uid, email];
}

class AuthFailure extends AuthState {
  const AuthFailure(this.message);
  final String message;

  @override
  List<Object> get props => [message];
}
