part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthSignUpRequested extends AuthEvent {
  const AuthSignUpRequested({required this.email, required this.password});
  final String email;
  final String password;

  @override
  List<Object> get props => [email, password];
}

class AuthSignInRequested extends AuthEvent {
  const AuthSignInRequested({required this.email, required this.password});
  final String email;
  final String password;

  @override
  List<Object> get props => [email, password];
}

class AuthLinkAnonymousRequested extends AuthEvent {
  const AuthLinkAnonymousRequested();
}

class AuthUserChanged extends AuthEvent {
  const AuthUserChanged(this.user);
  final User? user;

  @override
  List<Object?> get props => [user?.uid];
}
