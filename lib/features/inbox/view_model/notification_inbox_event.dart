part of 'notification_inbox_bloc.dart';

abstract class NotificationInboxEvent extends Equatable {
  const NotificationInboxEvent();

  @override
  List<Object?> get props => [];
}

class InboxOpened extends NotificationInboxEvent {
  const InboxOpened();
}

/// Fired when the app comes back to the foreground. The inbox re-reads
/// the local Hive box to surface anything the background isolate persisted.
class AppResumed extends NotificationInboxEvent {
  const AppResumed();
}

class MessageReceived extends NotificationInboxEvent {
  const MessageReceived(this.message);
  final PushMessage message;

  @override
  List<Object> get props => [message];
}

class MessageMarkedRead extends NotificationInboxEvent {
  const MessageMarkedRead(this.messageId);
  final String messageId;

  @override
  List<Object> get props => [messageId];
}

class MessageDeleted extends NotificationInboxEvent {
  const MessageDeleted(this.messageId);
  final String messageId;

  @override
  List<Object> get props => [messageId];
}

class InboxCleared extends NotificationInboxEvent {
  const InboxCleared();
}

/// Inline reply text submitted via a notification action button.
/// In a real chat app this would call a backend API; here we just log.
class MessageReplied extends NotificationInboxEvent {
  const MessageReplied({required this.messageId, required this.text});
  final String messageId;
  final String text;

  @override
  List<Object> get props => [messageId, text];
}
