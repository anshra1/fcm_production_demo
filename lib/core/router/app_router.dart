import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/push_message.dart';
import '../../presentation/screens/auth/auth_screen.dart';
import '../../presentation/screens/home/home_screen.dart';
import '../../presentation/screens/inbox/inbox_screen.dart';
import '../../presentation/screens/message_detail/message_detail_screen.dart';
import '../../presentation/screens/send_test/send_test_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/splash/splash_screen.dart';
import '../../presentation/screens/topics/topics_screen.dart';

// Exposed so FcmService/BLoCs can push deep-link routes externally.
final appRouterKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: appRouterKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/auth',
      builder: (context, state) => const AuthScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
      routes: [
        GoRoute(
          path: 'inbox',
          builder: (context, state) => const InboxScreen(),
        ),
        GoRoute(
          path: 'topics',
          builder: (context, state) => const TopicsScreen(),
        ),
        GoRoute(
          path: 'send-test',
          builder: (context, state) => const SendTestScreen(),
        ),
        GoRoute(
          path: 'settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    ),
    // Deep-link target: /messages/:id
    GoRoute(
      path: '/messages/:id',
      builder: (context, state) {
        final message = state.extra as PushMessage?;
        return MessageDetailScreen(
          messageId: state.pathParameters['id']!,
          message: message,
        );
      },
    ),
  ],
);
