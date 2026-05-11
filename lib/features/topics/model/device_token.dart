import 'package:equatable/equatable.dart';

enum TokenPlatform { android, ios }

class DeviceToken extends Equatable {
  const DeviceToken({
    required this.token,
    required this.platform,
    required this.userId,
    required this.updatedAt,
  });

  final String token;
  final TokenPlatform platform;
  final String userId;
  final DateTime updatedAt;

  @override
  List<Object> get props => [token, platform, userId, updatedAt];
}
