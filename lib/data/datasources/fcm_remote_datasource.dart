import '../../core/services/fcm_service.dart';
import '../../domain/entities/push_message.dart';

abstract class FcmRemoteDataSource {
  Stream<PushMessage> get messageStream;
  Stream<String> get tapRouteStream;
  Stream<String> get onTokenRefresh;
  Future<String?> getToken();
  Future<void> subscribeToTopic(String topic);
  Future<void> unsubscribeFromTopic(String topic);
}

class FcmRemoteDataSourceImpl implements FcmRemoteDataSource {
  FcmRemoteDataSourceImpl(this._fcmService);

  final FcmService _fcmService;

  @override
  Stream<PushMessage> get messageStream => _fcmService.messageStream;

  @override
  Stream<String> get tapRouteStream => _fcmService.tapRouteStream;

  @override
  Stream<String> get onTokenRefresh => _fcmService.onTokenRefresh;

  @override
  Future<String?> getToken() => _fcmService.getToken();

  @override
  Future<void> subscribeToTopic(String topic) =>
      _fcmService.subscribeToTopic(topic);

  @override
  Future<void> unsubscribeFromTopic(String topic) =>
      _fcmService.unsubscribeFromTopic(topic);
}
