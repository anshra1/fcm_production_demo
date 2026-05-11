import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/services/auth_lifecycle_service.dart';
import 'package:fcm_production_demo/core/services/error_reporter.dart';
import 'package:fcm_production_demo/core/services/pending_route.dart';
import 'package:fcm_production_demo/features/notifications/view_model/fcm_bootstrap_bloc.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final FcmBootstrapBloc _bootstrapBloc;

  @override
  void initState() {
    super.initState();
    _bootstrapBloc = sl<FcmBootstrapBloc>();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final auth = sl<FirebaseAuth>();
    // If no user exists at all, route to the auth screen. After successful
    // sign-in (or "continue without account"), the user is back here next
    // app launch and we proceed to FCM bootstrap.
    if (auth.currentUser == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/auth');
      });
      return;
    }
    final userId = auth.currentUser!.uid;
    await ErrorReporter.instance.setUserId(userId);
    _bootstrapBloc.add(AppStarted(userId: userId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bootstrapBloc,
      child: BlocListener<FcmBootstrapBloc, FcmBootstrapState>(
        listener: (context, state) {
          // Once we have a token + uid, hand off to the auth lifecycle service
          // which then keeps token bindings in sync as the auth user changes.
          if (state is FcmBootstrapReady) {
            sl<AuthLifecycleService>().start(
              initialUserId: sl<FirebaseAuth>().currentUser!.uid,
              initialToken: state.token,
            );
          }

          final isTerminal = state is FcmBootstrapReady ||
              state is FcmPermissionDenied ||
              state is FcmBootstrapError;
          if (!isTerminal) return;

          // Cold-start from notification tap: navigate to home, then push
          // the deep-link route on top so the user can hit Back to reach home.
          context.go('/home');
          final pending = PendingRoute.consume();
          if (pending != null) {
            // Defer push to next frame so /home is mounted first.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) context.push(pending);
            });
          }
        },
        child: const Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_active, size: 64, color: Colors.deepPurple),
                SizedBox(height: 24),
                Text(
                  'FCM Production Demo',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 16),
                CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _bootstrapBloc.close();
    super.dispose();
  }
}
