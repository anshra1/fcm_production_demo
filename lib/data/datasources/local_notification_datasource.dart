import '../../core/services/local_notification_service.dart';
import '../../domain/entities/push_message.dart';

abstract class LocalNotificationDataSource {
  Future<void> show(PushMessage message);
  Stream<String> get tapRouteStream;
}

class LocalNotificationDataSourceImpl implements LocalNotificationDataSource {
  LocalNotificationDataSourceImpl(this._service);

  final LocalNotificationService _service;

  @override
  Future<void> show(PushMessage message) => _service.show(message);

  @override
  Stream<String> get tapRouteStream => _service.tapRouteStream;
}
