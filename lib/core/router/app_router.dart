import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:fcm_production_demo/features/notifications/model/push_message.dart';
import 'package:fcm_production_demo/features/auth/view/auth_screen.dart';
import 'package:fcm_production_demo/features/home/view/home_screen.dart';
import 'package:fcm_production_demo/features/inbox/view/inbox_screen.dart';
import 'package:fcm_production_demo/features/inbox/view/message_detail_screen.dart';
import 'package:fcm_production_demo/features/send_test/view/send_test_screen.dart';
import 'package:fcm_production_demo/features/settings/view/settings_screen.dart';
import 'package:fcm_production_demo/features/auth/view/splash_screen.dart';
import 'package:fcm_production_demo/features/topics/view/topics_screen.dart';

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
