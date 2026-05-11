import 'package:fcm_production_demo/features/notifications/model/push_message.dart';

class PushMessageDto {
  const PushMessageDto({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.imageUrl,
    this.route,
    this.data = const {},
    this.status = 'unread',
    this.type = 'plain',
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final String? imageUrl;
  final String? route;
  final Map<String, dynamic> data;
  final String status;
  final String type;

  factory PushMessageDto.fromEntity(PushMessage entity) {
    return PushMessageDto(
      id: entity.id,
      title: entity.title,
      body: entity.body,
      receivedAt: entity.receivedAt,
      imageUrl: entity.imageUrl,
      route: entity.route,
      data: entity.data,
      status: entity.status.name,
      type: entity.type.name,
    );
  }

  factory PushMessageDto.fromJson(Map<String, dynamic> json) {
    return PushMessageDto(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      receivedAt: DateTime.parse(json['receivedAt'] as String),
      imageUrl: json['imageUrl'] as String?,
      route: json['route'] as String?,
      data: Map<String, dynamic>.from(json['data'] as Map? ?? {}),
      status: json['status'] as String? ?? 'unread',
      type: json['type'] as String? ?? 'plain',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'receivedAt': receivedAt.toIso8601String(),
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (route != null) 'route': route,
        'data': data,
        'status': status,
        'type': type,
      };

  PushMessage toEntity() {
    return PushMessage(
      id: id,
      title: title,
      body: body,
      receivedAt: receivedAt,
      imageUrl: imageUrl,
      route: route,
      data: data,
      status: MessageStatus.values.firstWhere(
        (s) => s.name == status,
        orElse: () => MessageStatus.unread,
      ),
      type: NotificationPayloadType.values.firstWhere(
        (t) => t.name == type,
        orElse: () => NotificationPayloadType.plain,
      ),
    );
  }
}
