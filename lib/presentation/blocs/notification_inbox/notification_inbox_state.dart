part of 'notification_inbox_bloc.dart';

abstract class NotificationInboxState extends Equatable {
  const NotificationInboxState();

  @override
  List<Object?> get props => [];
}

class InboxLoading extends NotificationInboxState {
  const InboxLoading();
}

class InboxLoaded extends NotificationInboxState {
  const InboxLoaded(this.messages);
  final List<PushMessage> messages;

  int get unreadCount =>
      messages.where((m) => m.status == MessageStatus.unread).length;

  @override
  List<Object> get props => [messages];
}

class InboxEmpty extends NotificationInboxState {
  const InboxEmpty();
}

class InboxError extends NotificationInboxState {
  const InboxError(this.message);
  final String message;

  @override
  List<Object> get props => [message];
}
