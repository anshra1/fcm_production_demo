part of 'fcm_bootstrap_bloc.dart';

abstract class FcmBootstrapEvent extends Equatable {
  const FcmBootstrapEvent();

  @override
  List<Object?> get props => [];
}

class AppStarted extends FcmBootstrapEvent {
  const AppStarted({required this.userId});
  final String userId;

  @override
  List<Object> get props => [userId];
}

class TokenRefreshed extends FcmBootstrapEvent {
  const TokenRefreshed(this.token);
  final String token;

  @override
  List<Object> get props => [token];
}
