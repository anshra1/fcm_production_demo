import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/services/auth_lifecycle_service.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AuthorizationStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final status = await FcmService.instance.getPermissionStatus();
    if (mounted) setState(() => _status = status);
  }

  /// Re-request permission. The flow differs by platform:
  ///   - iOS: if user denied, the system NEVER re-shows the prompt.
  ///         Only path is opening Settings.app.
  ///   - Android 13+: requestPermission() shows the prompt up to 2 times,
  ///         then "don't ask again" kicks in. After that → settings only.
  ///   - Older Android: notifications are on by default; only path to
  ///         "off" is system settings, so we open settings directly.
  Future<void> _onPermissionAction() async {
    setState(() => _busy = true);
    try {
      final current = await FcmService.instance.getPermissionStatus();

      if (current == AuthorizationStatus.authorized ||
          current == AuthorizationStatus.provisional) {
        // Already granted — give the user a path to disable via settings.
        await openAppSettings();
      } else {
        final result = await FcmService.instance.rerequestPermission();
        if (result == AuthorizationStatus.denied && mounted) {
          // User denied (or system suppressed the prompt). Push them to
          // system settings — this is the only remaining route.
          final wantsSettings = await _confirmOpenSettings();
          if (wantsSettings) await openAppSettings();
        }
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _loadStatus();
      }
    }
  }

  Future<void> _onSignOut() async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Sign out?'),
            content: const Text(
              'Your FCM token will be unbound from this account. You\'ll '
              'be signed back in as a new anonymous user.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await sl<AuthLifecycleService>().signOut();
      if (mounted) context.go('/auth');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmOpenSettings() async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Notifications disabled'),
            content: const Text(
              'The system will no longer show the permission prompt. '
              'You can still enable notifications from system settings.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Open Settings'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Notification Permission',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            _PermissionRow(status: _status),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _onPermissionAction,
              icon: const Icon(Icons.settings),
              label: Text(
                _status == AuthorizationStatus.authorized
                    ? 'Open System Settings'
                    : 'Request / Open Settings',
              ),
            ),
            const SizedBox(height: 24),
            const Text('Account',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.person, color: Colors.deepPurple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    FirebaseAuth.instance.currentUser?.uid ?? '(no user)',
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout, color: Colors.red),
              label: const Text('Sign out',
                  style: TextStyle(color: Colors.red)),
              onPressed: _onSignOut,
            ),
            const SizedBox(height: 24),
            const Text('How notifications are delivered',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            const Text(
              '• Foreground: FCM delivers to onMessage stream\n'
              '• Background: OS shows notification; tap fires onMessageOpenedApp\n'
              '• Terminated: tap fires getInitialMessage on cold start\n'
              '• Token rotates: onTokenRefresh fires, we re-save to Firestore',
              style: TextStyle(fontSize: 13, height: 1.8),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({this.status});
  final AuthorizationStatus? status;

  @override
  Widget build(BuildContext context) {
    if (status == null) return const LinearProgressIndicator();

    Color color;
    IconData icon;
    String label;

    switch (status!) {
      case AuthorizationStatus.authorized:
        color = Colors.green;
        icon = Icons.check_circle;
        label = 'Authorized';
        break;
      case AuthorizationStatus.provisional:
        color = Colors.orange;
        icon = Icons.info;
        label = 'Provisional (silent delivery only)';
        break;
      case AuthorizationStatus.denied:
        color = Colors.red;
        icon = Icons.cancel;
        label = 'Denied — open system settings to re-enable';
        break;
      default:
        color = Colors.grey;
        icon = Icons.help;
        label = 'Not determined';
    }

    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Expanded(
            child: Text(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w500))),
      ],
    );
  }
}
