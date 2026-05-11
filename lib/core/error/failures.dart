abstract class Failure {
  const Failure(this.message);
  final String message;
}

class PermissionDeniedFailure extends Failure {
  const PermissionDeniedFailure()
      : super('Notification permission was denied by the user.');
}

class TokenFailure extends Failure {
  const TokenFailure(super.message);
}

class FirestoreFailure extends Failure {
  const FirestoreFailure(super.message);
}

class CacheFailure extends Failure {
  const CacheFailure(super.message);
}
