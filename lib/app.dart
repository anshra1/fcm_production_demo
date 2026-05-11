import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/service_locator.dart';
import 'core/router/app_router.dart';
import 'package:fcm_production_demo/features/inbox/view_model/notification_inbox_bloc.dart';

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  // Inbox bloc is hoisted to the App level so its subscription to the FCM
  // message stream survives across screen navigation. Otherwise, messages
  // received while the user is on the Home screen but BEFORE they open the
  // Inbox would be missed by the BLoC's stream listener.
  late final NotificationInboxBloc _inboxBloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inboxBloc = sl<NotificationInboxBloc>()..add(const InboxOpened());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inboxBloc.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // resumed = user is interacting with the app again.
    // This is when we drain background-isolate-persisted messages.
    if (state == AppLifecycleState.resumed) {
      _inboxBloc.add(const AppResumed());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _inboxBloc,
      child: MaterialApp.router(
        title: 'FCM Production Demo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.deepPurple,
          useMaterial3: true,
        ),
        routerConfig: appRouter,
      ),
    );
  }
}
