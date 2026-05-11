import 'package:flutter/material.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';
import '../../../core/di/service_locator.dart';
import 'package:fcm_production_demo/features/send_test/datasource/notification_sender_datasource.dart';

/// Demo control panel — sends notifications to your own device.
///
/// To actually receive what you send:
///   1. Background or terminate the app, OR keep it foregrounded to see the
///      flutter_local_notifications-rendered banner
///   2. Watch console for [FCM Foreground/BG Tap/Background] logs
///   3. Open the Inbox to see persisted history
///
/// Note: silent pushes will NOT show a banner — you'll only see them in the
/// console logs and in Hive storage. That's the point of "silent."
class SendTestScreen extends StatefulWidget {
  const SendTestScreen({super.key});

  @override
  State<SendTestScreen> createState() => _SendTestScreenState();
}

class _SendTestScreenState extends State<SendTestScreen> {
  late final NotificationSenderDataSource _sender;
  String? _lastResult;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _sender = sl<NotificationSenderDataSource>();
  }

  Future<void> _sendToSelf(NotificationVariant variant) async {
    setState(() {
      _sending = true;
      _lastResult = 'Sending ${variant.displayName}...';
    });
    try {
      final result = await _sender.sendToSelf(variant);
      setState(() {
        _lastResult = result.successCount > 0
            ? '✓ Delivered to ${result.successCount} device(s)'
            : '⚠ No devices received it. Check token registration.';
      });
    } catch (e) {
      setState(() => _lastResult = '✗ Error: $e');
    } finally {
      setState(() => _sending = false);
    }
  }

  Future<void> _sendToTopic(NotificationVariant variant) async {
    setState(() {
      _sending = true;
      _lastResult = 'Broadcasting to "${AppConstants.topicGeneral}"...';
    });
    try {
      await _sender.sendToTopic(AppConstants.topicGeneral, variant);
      setState(() {
        _lastResult = '✓ Topic broadcast queued. '
            'Subscribe in the Topics screen to receive.';
      });
    } catch (e) {
      setState(() => _lastResult = '✗ Error: $e');
    } finally {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Send Test Notifications'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Header(text: 'Send to your own device'),
          ...NotificationVariant.values.map(
            (v) => _VariantTile(
              variant: v,
              onTap: _sending ? null : () => _sendToSelf(v),
            ),
          ),
          const SizedBox(height: 24),
          _Header(text: 'Broadcast to topic "${AppConstants.topicGeneral}"'),
          ListTile(
            leading: const Icon(Icons.campaign, color: Colors.deepPurple),
            title: const Text('Send to topic'),
            subtitle: const Text('Anyone subscribed will receive it.'),
            trailing: const Icon(Icons.send),
            onTap: _sending
                ? null
                : () => _sendToTopic(NotificationVariant.plain),
          ),
          const SizedBox(height: 24),
          if (_lastResult != null)
            Card(
              color: Colors.deepPurple.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (_sending)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(Icons.info_outline,
                          size: 18, color: Colors.deepPurple),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _lastResult!,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          const _TestingTips(),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey[600],
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _VariantTile extends StatelessWidget {
  const _VariantTile({required this.variant, this.onTap});
  final NotificationVariant variant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(_iconFor(variant), color: Colors.deepPurple),
        title: Text(variant.displayName),
        subtitle: Text(_descFor(variant)),
        trailing: const Icon(Icons.send, size: 18),
        enabled: onTap != null,
        onTap: onTap,
      ),
    );
  }

  IconData _iconFor(NotificationVariant v) {
    switch (v) {
      case NotificationVariant.plain:
        return Icons.notifications;
      case NotificationVariant.withDeepLink:
        return Icons.link;
      case NotificationVariant.withImage:
        return Icons.image;
      case NotificationVariant.withActions:
        return Icons.touch_app;
      case NotificationVariant.silent:
        return Icons.sync;
      case NotificationVariant.highPriority:
        return Icons.priority_high;
    }
  }

  String _descFor(NotificationVariant v) {
    switch (v) {
      case NotificationVariant.plain:
        return 'Basic title + body, default channel';
      case NotificationVariant.withDeepLink:
        return 'Tap navigates to /messages/:id';
      case NotificationVariant.withImage:
        return 'BigPicture (Android) / rich attachment (iOS)';
      case NotificationVariant.withActions:
        return 'High-priority channel, heads-up display';
      case NotificationVariant.silent:
        return 'Data-only — no UI, only console logs';
      case NotificationVariant.highPriority:
        return 'Bypasses Doze mode (use sparingly)';
    }
  }
}

class _TestingTips extends StatelessWidget {
  const _TestingTips();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.amber.shade50,
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb, size: 16, color: Colors.amber),
                SizedBox(width: 4),
                Text('Testing tips',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            SizedBox(height: 8),
            Text(
              '• To see foreground vs background behavior, send → swipe app away → tap notification.\n'
              '• Cold-start: kill the app → send → tap → app starts on /messages/:id.\n'
              '• Silent pushes never show UI — check Inbox + console only.\n'
              '• If "0 devices received it", your token isn\'t in Firestore yet.',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
