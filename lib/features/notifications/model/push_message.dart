import 'package:equatable/equatable.dart';

enum MessageStatus { unread, read }

enum NotificationPayloadType { plain, image, silent, withActions }

class PushMessage extends Equatable {
  const PushMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.imageUrl,
    this.route,
    this.data = const {},
    this.status = MessageStatus.unread,
    this.type = NotificationPayloadType.plain,
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final String? imageUrl;

  /// Deep-link route encoded in the payload (e.g. "/messages/123")
  final String? route;

  final Map<String, dynamic> data;
  final MessageStatus status;
  final NotificationPayloadType type;

  PushMessage copyWith({
    String? id,
    String? title,
    String? body,
    DateTime? receivedAt,
    String? imageUrl,
    String? route,
    Map<String, dynamic>? data,
    MessageStatus? status,
    NotificationPayloadType? type,
  }) {
    return PushMessage(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      receivedAt: receivedAt ?? this.receivedAt,
      imageUrl: imageUrl ?? this.imageUrl,
      route: route ?? this.route,
      data: data ?? this.data,
      status: status ?? this.status,
      type: type ?? this.type,
    );
  }

  @override
  List<Object?> get props =>
      [id, title, body, receivedAt, imageUrl, route, data, status, type];
}
