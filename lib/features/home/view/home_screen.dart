import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';
import 'package:fcm_production_demo/features/inbox/datasource/unread_counter_datasource.dart';
import 'package:fcm_production_demo/features/inbox/view_model/notification_inbox_bloc.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _token;

  @override
  void initState() {
    super.initState();
    _loadToken();
    _listenDeepLinks();
  }

  Future<void> _loadToken() async {
    final token = await FcmService.instance.getToken();
    if (mounted) setState(() => _token = token);
  }

  void _listenDeepLinks() {
    // Handle deep links from notification taps while app is in foreground/BG.
    FcmService.instance.tapRouteStream.listen((route) {
      if (mounted) context.push(route);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<NotificationInboxBloc, NotificationInboxState>(
      // Navigate to message detail when a new message arrives and is tapped.
      listener: (context, state) {},
      child: Scaffold(
        appBar: AppBar(
          title: const Text('FCM Production Demo'),
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
          actions: [
            // Server-driven unread count. We prefer this over the local
            // bloc's count because the server is the source of truth across
            // multiple devices: a notification opened on phone A should
            // decrement the badge on phone B.
            StreamBuilder<int>(
              stream: () {
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid == null) return const Stream<int>.empty();
                return sl<UnreadCounterDataSource>().watchCount(uid);
              }(),
              builder: (context, snapshot) {
                final unread = snapshot.data ?? 0;
                return Stack(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications),
                      onPressed: () => context.push('/home/inbox'),
                    ),
                    if (unread > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$unread',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TokenCard(token: _token),
              const SizedBox(height: 16),
              _NavCard(
                icon: Icons.inbox,
                title: 'Notification Inbox',
                subtitle: 'View all received notifications',
                onTap: () => context.push('/home/inbox'),
              ),
              const SizedBox(height: 12),
              _NavCard(
                icon: Icons.send,
                title: 'Send Test Notification',
                subtitle: 'Trigger every payload variant end-to-end',
                onTap: () => context.push('/home/send-test'),
              ),
              const SizedBox(height: 12),
              _NavCard(
                icon: Icons.topic,
                title: 'Topic Subscriptions',
                subtitle: 'Subscribe/unsubscribe from FCM topics',
                onTap: () => context.push('/home/topics'),
              ),
              const SizedBox(height: 12),
              _NavCard(
                icon: Icons.settings,
                title: 'Settings',
                subtitle: 'Permission status & debug info',
                onTap: () => context.push('/home/settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokenCard extends StatelessWidget {
  const _TokenCard({this.token});
  final String? token;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.key, color: Colors.deepPurple),
                SizedBox(width: 8),
                Text('FCM Token',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            if (token == null)
              const LinearProgressIndicator()
            else
              Text(
                token!,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 8),
            if (token != null)
              TextButton.icon(
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy token'),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: token!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Token copied to clipboard')),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Colors.deepPurple),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
