import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:fcm_production_demo/core/services/analytics_service.dart';
import 'package:fcm_production_demo/features/notifications/service/local_notification_service.dart';
import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/features/notifications/repository/notification_repository.dart';

part 'notification_inbox_event.dart';
part 'notification_inbox_state.dart';

class NotificationInboxBloc
    extends Bloc<NotificationInboxEvent, NotificationInboxState> {
  NotificationInboxBloc({required NotificationRepository notificationRepository})
      : _repo = notificationRepository,
        super(const InboxLoading()) {
    on<InboxOpened>(_onInboxOpened);
    on<AppResumed>(_onAppResumed);
    on<MessageReceived>(_onMessageReceived);
    on<MessageMarkedRead>(_onMessageMarkedRead);
    on<MessageDeleted>(_onMessageDeleted);
    on<InboxCleared>(_onInboxCleared);
    on<MessageReplied>(_onMessageReplied);

    // Subscribe to the live stream from FcmService.
    // Messages arrive here from all 3 delivery paths.
    _messageSub = _repo.messageStream.listen(
      (msg) => add(MessageReceived(msg)),
    );

    // Subscribe to action button taps from local notifications.
    _actionSub = LocalNotificationService.instance.actionStream.listen((evt) {
      final parsed = LocalNotificationService.parsePayload(evt.payload);
      if (parsed.messageId.isNotEmpty) {
        AnalyticsService.instance.logAction(
          actionId: evt.actionId,
          messageId: parsed.messageId,
        );
      }
      switch (evt.actionId) {
        case NotificationActions.markAsRead:
          if (parsed.messageId.isNotEmpty) {
            add(MessageMarkedRead(parsed.messageId));
          }
        case NotificationActions.reply:
          if (parsed.messageId.isNotEmpty && evt.input != null) {
            add(MessageReplied(
              messageId: parsed.messageId,
              text: evt.input!,
            ));
          }
      }
    });
  }

  final NotificationRepository _repo;
  StreamSubscription<PushMessage>? _messageSub;
  StreamSubscription<NotificationActionEvent>? _actionSub;

  Future<void> _onInboxOpened(
    InboxOpened event,
    Emitter<NotificationInboxState> emit,
  ) async {
    emit(const InboxLoading());
    try {
      final messages = await _repo.getCachedMessages();
      _emitMessages(messages, emit);
    } catch (e) {
      emit(InboxError(e.toString()));
    }
  }

  Future<void> _onAppResumed(
    AppResumed event,
    Emitter<NotificationInboxState> emit,
  ) async {
    // Drain anything the background isolate persisted while we were off-screen.
    // We don't show a loading state — silently merge into the existing list.
    try {
      final messages = await _repo.refreshFromStore();
      _emitMessages(messages, emit);
    } catch (e) {
      // Resume drain failures are non-fatal; keep showing what we have.
    }
  }

  Future<void> _onMessageReceived(
    MessageReceived event,
    Emitter<NotificationInboxState> emit,
  ) async {
    // Persist first so it survives app restarts.
    await _repo.cacheMessage(event.message);

    final updated = _currentMessages()..insert(0, event.message);
    _emitMessages(updated, emit);
  }

  Future<void> _onMessageMarkedRead(
    MessageMarkedRead event,
    Emitter<NotificationInboxState> emit,
  ) async {
    await _repo.markAsRead(event.messageId);
    final messages = _currentMessages()
        .map((m) => m.id == event.messageId
            ? m.copyWith(status: MessageStatus.read)
            : m)
        .toList();
    _emitMessages(messages, emit);
  }

  Future<void> _onMessageDeleted(
    MessageDeleted event,
    Emitter<NotificationInboxState> emit,
  ) async {
    await _repo.deleteMessage(event.messageId);
    final messages = _currentMessages()
      ..removeWhere((m) => m.id == event.messageId);
    _emitMessages(messages, emit);
  }

  Future<void> _onInboxCleared(
    InboxCleared event,
    Emitter<NotificationInboxState> emit,
  ) async {
    await _repo.clearAll();
    
    emit(const InboxEmpty());
  }

  Future<void> _onMessageReplied(
    MessageReplied event,
    Emitter<NotificationInboxState> emit,
  ) async {
    // Production: POST the reply to your backend here. We just log + mark read.
    debugPrint(
        '[Inbox] Reply to ${event.messageId}: "${event.text}"');
    await _repo.markAsRead(event.messageId);
    final messages = _currentMessages()
        .map((m) => m.id == event.messageId
            ? m.copyWith(status: MessageStatus.read)
            : m)
        .toList();
    _emitMessages(messages, emit);
  }

  List<PushMessage> _currentMessages() {
    return state is InboxLoaded
        ? List<PushMessage>.from((state as InboxLoaded).messages)
        : [];
  }

  void _emitMessages(
      List<PushMessage> messages, Emitter<NotificationInboxState> emit) {
    if (messages.isEmpty) {
      emit(const InboxEmpty());
    } else {
      emit(InboxLoaded(messages));
    }
  }

  @override
  Future<void> close() {
    _messageSub?.cancel();
    _actionSub?.cancel();
    return super.close();
  }
}
