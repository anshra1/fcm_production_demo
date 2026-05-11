import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/di/service_locator.dart';
import 'package:fcm_production_demo/core/services/analytics_service.dart';
import 'package:fcm_production_demo/features/notifications/service/local_notification_service.dart';
import 'package:fcm_production_demo/features/inbox/datasource/unread_counter_datasource.dart';
import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/features/inbox/view_model/notification_inbox_bloc.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  @override
  void initState() {
    super.initState();
    // Opening the inbox = the user has acknowledged everything.
    LocalNotificationService.instance.cancelAll();
    // Tell the server: reset unread counter + push silent badge=0 to iOS.
    // Fire-and-forget; failure is non-critical.
    sl<UnreadCounterDataSource>().clear().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BlocBuilder<NotificationInboxBloc, NotificationInboxState>(
          builder: (context, state) {
            final unread =
                state is InboxLoaded ? state.unreadCount : 0;
            return Text(
                unread > 0 ? 'Inbox ($unread unread)' : 'Inbox');
          },
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          BlocBuilder<NotificationInboxBloc, NotificationInboxState>(
            builder: (context, state) {
              if (state is! InboxLoaded) return const SizedBox();
              return IconButton(
                icon: const Icon(Icons.delete_sweep),
                tooltip: 'Clear all',
                onPressed: () {
                  context
                      .read<NotificationInboxBloc>()
                      .add(const InboxCleared());
                },
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationInboxBloc, NotificationInboxState>(
        builder: (context, state) {
          if (state is InboxLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is InboxEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No notifications yet',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }
          if (state is InboxLoaded) {
            return ListView.separated(
              itemCount: state.messages.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final msg = state.messages[index];
                return _MessageTile(
                  message: msg,
                  onTap: () {
                    context
                        .read<NotificationInboxBloc>()
                        .add(MessageMarkedRead(msg.id));
                    AnalyticsService.instance.logOpened(msg);
                    context.push('/messages/${msg.id}', extra: msg);
                  },
                  onDismiss: () {
                    context
                        .read<NotificationInboxBloc>()
                        .add(MessageDeleted(msg.id));
                  },
                );
              },
            );
          }
          return const SizedBox();
        },
      ),
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({
    required this.message,
    required this.onTap,
    required this.onDismiss,
  });

  final PushMessage message;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isUnread = message.status == MessageStatus.unread;

    return Dismissible(
      key: Key(message.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDismiss(),
      child: ListTile(
        tileColor: isUnread ? Colors.deepPurple.withValues(alpha: 0.05) : null,
        leading: CircleAvatar(
          backgroundColor:
              isUnread ? Colors.deepPurple : Colors.grey[300],
          child: Icon(
            _iconForType(message.type),
            color: isUnread ? Colors.white : Colors.grey,
            size: 20,
          ),
        ),
        title: Text(
          message.title,
          style: TextStyle(
            fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.body,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              DateFormat('MMM d, h:mm a').format(message.receivedAt),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        trailing: isUnread
            ? const CircleAvatar(
                radius: 5,
                backgroundColor: Colors.deepPurple,
              )
            : null,
        onTap: onTap,
      ),
    );
  }

  IconData _iconForType(NotificationPayloadType type) {
    switch (type) {
      case NotificationPayloadType.image:
        return Icons.image;
      case NotificationPayloadType.silent:
        return Icons.sync;
      case NotificationPayloadType.withActions:
        return Icons.touch_app;
      default:
        return Icons.notifications;
    }
  }
}
