import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';

import '../../data/datasources/fcm_remote_datasource.dart';
import '../../data/datasources/local_notification_datasource.dart';
import '../../data/datasources/notification_local_datasource.dart';
import '../../data/datasources/notification_sender_datasource.dart';
import '../../data/datasources/token_backend_datasource.dart';
import '../../data/datasources/unread_counter_datasource.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../data/repositories/token_repository_impl.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/repositories/token_repository.dart';
import '../../presentation/blocs/fcm_bootstrap/fcm_bootstrap_bloc.dart';
import '../../presentation/blocs/notification_inbox/notification_inbox_bloc.dart';
import '../../presentation/blocs/topic_subscription/topic_subscription_bloc.dart';
import '../services/auth_lifecycle_service.dart';
import '../services/fcm_service.dart';
import '../services/local_notification_service.dart';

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
