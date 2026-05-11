import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';

import 'package:fcm_production_demo/features/notifications/datasource/fcm_remote_datasource.dart';
import 'package:fcm_production_demo/features/notifications/datasource/local_notification_datasource.dart';
import 'package:fcm_production_demo/features/notifications/datasource/notification_local_datasource.dart';
import 'package:fcm_production_demo/features/send_test/datasource/notification_sender_datasource.dart';
import 'package:fcm_production_demo/features/topics/datasource/token_backend_datasource.dart';
import 'package:fcm_production_demo/features/inbox/datasource/unread_counter_datasource.dart';
import 'package:fcm_production_demo/features/notifications/repository/notification_repository_impl.dart';
import 'package:fcm_production_demo/features/topics/repository/token_repository_impl.dart';
import 'package:fcm_production_demo/features/notifications/repository/notification_repository.dart';
import 'package:fcm_production_demo/features/topics/repository/token_repository.dart';
import 'package:fcm_production_demo/features/notifications/view_model/fcm_bootstrap_bloc.dart';
import 'package:fcm_production_demo/features/inbox/view_model/notification_inbox_bloc.dart';
import 'package:fcm_production_demo/features/topics/view_model/topic_subscription_bloc.dart';
import '../services/auth_lifecycle_service.dart';
import 'package:fcm_production_demo/features/notifications/service/fcm_service.dart';
import 'package:fcm_production_demo/features/notifications/service/local_notification_service.dart';

final sl = GetIt.instance;

Future<void> setupServiceLocator() async {
  // External
  sl.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);
  sl.registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance);
  sl.registerLazySingleton<FirebaseFunctions>(
      () => FirebaseFunctions.instanceFor(region: 'us-central1'));

  // Core services (already initialized in main.dart)
  sl.registerLazySingleton<FcmService>(() => FcmService.instance);
  sl.registerLazySingleton<LocalNotificationService>(
      () => LocalNotificationService.instance);

  // Data sources
  sl.registerLazySingleton<FcmRemoteDataSource>(
      () => FcmRemoteDataSourceImpl(sl()));
  sl.registerLazySingleton<LocalNotificationDataSource>(
      () => LocalNotificationDataSourceImpl(sl()));
  sl.registerLazySingleton<NotificationLocalDataSource>(
      () => NotificationLocalDataSourceImpl());
  sl.registerLazySingleton<TokenBackendDataSource>(
      () => TokenBackendDataSourceImpl(sl()));
  sl.registerLazySingleton<NotificationSenderDataSource>(
    () => NotificationSenderDataSourceImpl(firestore: sl(), auth: sl()),
  );
  sl.registerLazySingleton<UnreadCounterDataSource>(
    () => UnreadCounterDataSourceImpl(firestore: sl(), functions: sl()),
  );

  // Repositories
  sl.registerLazySingleton<NotificationRepository>(
    () => NotificationRepositoryImpl(
      fcmDataSource: sl(),
      localNotifDataSource: sl(),
      localDataSource: sl(),
    ),
  );
  sl.registerLazySingleton<TokenRepository>(
    () => TokenRepositoryImpl(
      fcmDataSource: sl(),
      backendDataSource: sl(),
    ),
  );
  sl.registerLazySingleton<AuthLifecycleService>(
    () => AuthLifecycleService(auth: sl(), tokenRepository: sl()),
  );

  // BLoCs (factory — new instance per widget tree injection)
  sl.registerFactory<FcmBootstrapBloc>(
    () => FcmBootstrapBloc(tokenRepository: sl()),
  );
  sl.registerFactory<NotificationInboxBloc>(
    () => NotificationInboxBloc(notificationRepository: sl()),
  );
  sl.registerFactory<TopicSubscriptionBloc>(
    () => TopicSubscriptionBloc(fcmService: sl()),
  );
}
