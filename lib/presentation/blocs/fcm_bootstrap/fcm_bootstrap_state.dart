part of 'fcm_bootstrap_bloc.dart';

abstract class FcmBootstrapState extends Equatable {
  const FcmBootstrapState();

  @override
  List<Object?> get props => [];
}

class FcmBootstrapInitial extends FcmBootstrapState {
  const FcmBootstrapInitial();
}

class FcmBootstrapLoading extends FcmBootstrapState {
  const FcmBootstrapLoading();
}

class FcmBootstrapReady extends FcmBootstrapState {
  const FcmBootstrapReady({required this.token});
  final String token;

  @override
  List<Object> get props => [token];
}

class FcmPermissionDenied extends FcmBootstrapState {
  const FcmPermissionDenied();
}

class FcmBootstrapError extends FcmBootstrapState {
  const FcmBootstrapError(this.message);
  final String message;

  @override
  List<Object> get props => [message];
}
