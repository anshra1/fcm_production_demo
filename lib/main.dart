import 'package:fcm_production_demo/features/notifications/service/local_notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/di/service_locator.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';
import 'core/services/hive_bootstrap.dart';
import 'package:fcm_production_demo/features/notifications/service/local_notification_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Firebase must initialize before any other Firebase call.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 2. Crashlytics: route all uncaught Flutter errors to Firebase.
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // 3. Initialize Hive BEFORE FCM. The FCM init flow may immediately
  //    invoke getInitialMessage(), which in turn writes to the inbox box.
  await HiveBootstrap.initInMainIsolate();

  // 4. Initialize services. FCM must register its background handler
  //    before any notification can arrive.
  await FcmService.instance.initialize();
  await LocalNotificationService.instance.initialize();

  // 5. Wire up dependency injection.
  await setupServiceLocator();

  runApp(const App());
}
