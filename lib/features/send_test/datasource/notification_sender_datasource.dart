import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';

/// Triggers notification sends from the client.
///
/// Two paths are supported, exposing both production patterns:
///
///  1. Firestore-write path (preferred):
///     Write a doc to /notifications/{auto-id}. The Cloud Function trigger
///     fans out the FCM send. Audit trail is automatic.
///     SECURITY: requires server-side rules to allow this OR an admin SDK
///     write — our rules deny client writes, so this path is for admins.
///
///  2. Callable function path:
///     Direct RPC to sendToUser/sendToTopic Cloud Functions. Synchronous
///     response with success/failure counts. Used when the caller needs
///     immediate feedback (e.g., the demo "Send Test" screen).
///
/// For this demo we use the callable path because the user IS the sender
/// (they're testing). In a real app, sends usually originate from admin
/// dashboards or system events — Firestore writes from a privileged backend.
abstract class NotificationSenderDataSource {
  Future<SendResult> sendToSelf(NotificationVariant variant);
  Future<void> sendToTopic(String topic, NotificationVariant variant);
}

class SendResult {
  const SendResult({
    required this.successCount,
    required this.failureCount,
    required this.invalidTokensRemoved,
  });
  final int successCount;
  final int failureCount;
  final int invalidTokensRemoved;
}

/// All the notification "shapes" we want to demonstrate.
enum NotificationVariant {
  plain,
  withDeepLink,
  withImage,
  withActions,
  silent,
  highPriority,
}

extension NotificationVariantPayload on NotificationVariant {
  Map<String, dynamic> buildPayload() {
    switch (this) {
      case NotificationVariant.plain:
        return {
          'title': 'Hello from FCM',
          'body': 'A simple text notification.',
          'type': 'plain',
        };
      case NotificationVariant.withDeepLink:
        final id = DateTime.now().millisecondsSinceEpoch.toString();
        return {
          'title': 'You got mail',
          'body': 'Tap to open message #$id',
          'type': 'plain',
          'route': '/messages/$id',
        };
      case NotificationVariant.withImage:
        return {
          'title': 'Look at this!',
          'body': 'A notification with a rich image attachment.',
          'type': 'image',
          'imageUrl':
              'https://images.unsplash.com/photo-1543946207-39bd91e70ca7?w=800',
        };
      case NotificationVariant.withActions:
        return {
          'title': 'Friend request',
          'body': 'Alex wants to connect with you.',
          'type': 'actions',
          'priority': 'high',
        };
      case NotificationVariant.silent:
        return {
          'title': 'Background sync',
          'body': '(should not be visible)',
          'type': 'silent',
          'priority': 'normal',
        };
      case NotificationVariant.highPriority:
        return {
          'title': 'URGENT',
          'body': 'High-priority message that bypasses Doze.',
          'type': 'plain',
          'priority': 'high',
        };
    }
  }

  String get displayName {
    switch (this) {
      case NotificationVariant.plain:
        return 'Plain text';
      case NotificationVariant.withDeepLink:
        return 'With deep link';
      case NotificationVariant.withImage:
        return 'With image';
      case NotificationVariant.withActions:
        return 'High priority (actions)';
      case NotificationVariant.silent:
        return 'Silent (data-only)';
      case NotificationVariant.highPriority:
        return 'High priority';
    }
  }
}

/// Implementation that uses Firestore-write path.
/// We use this instead of cloud_functions package to avoid adding another
/// dependency, and it demonstrates the "preferred" trigger pattern.
///
/// To make this work with our deny-by-default rules, the demo flips the
/// notifications/{id} rule open OR you run the admin SDK. For learning,
/// we'll temporarily allow authenticated writes — see firestore.rules
/// dev-mode block in the README.
class NotificationSenderDataSourceImpl implements NotificationSenderDataSource {
  NotificationSenderDataSourceImpl({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  })  : _firestore = firestore,
        _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  @override
  Future<SendResult> sendToSelf(NotificationVariant variant) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Not signed in.');
    }
    final payload = variant.buildPayload();
    final docRef = await _firestore
        .collection(AppConstants.collectionNotifications)
        .add({
      'target': {'type': 'user', 'value': uid},
      'payload': payload,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    debugPrint('[Sender] Notification request created: ${docRef.id}');

    // Wait briefly for the trigger to mutate status, then read result.
    await Future<void>.delayed(const Duration(seconds: 2));
    final snap = await docRef.get();
    final result = snap.data()?['result'] as Map<String, dynamic>?;
    return SendResult(
      successCount: (result?['successCount'] as int?) ?? 0,
      failureCount: (result?['failureCount'] as int?) ?? 0,
      invalidTokensRemoved: 0,
    );
  }

  @override
  Future<void> sendToTopic(String topic, NotificationVariant variant) async {
    final payload = variant.buildPayload();
    await _firestore.collection(AppConstants.collectionNotifications).add({
      'target': {'type': 'topic', 'value': topic},
      'payload': payload,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
