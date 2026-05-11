import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fcm_production_demo/core/constants/app_constants.dart';
import 'package:flutter/foundation.dart';

import 'package:fcm_production_demo/core/constants/app_constants.dart';

abstract class TokenBackendDataSource {
  Future<void> saveToken(String token, String userId);
  Future<void> deleteToken(String token, String userId);
}

/// Stores/removes device tokens in Firestore.
/// The Cloud Function reads from this collection to send targeted notifications.
class TokenBackendDataSourceImpl implements TokenBackendDataSource {
  TokenBackendDataSourceImpl(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<void> saveToken(String token, String userId) async {
    try {
      await _firestore
          .collection(AppConstants.collectionTokens)
          .doc(_docId(token, userId))
          .set({
        'token': token,
        'userId': userId,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'updatedAt': FieldValue.serverTimestamp(),
        'active': true,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[TokenBackend] Failed to save token: $e');
      rethrow;
    }
  }

  @override
  Future<void> deleteToken(String token, String userId) async {
    try {
      await _firestore
          .collection(AppConstants.collectionTokens)
          .doc(_docId(token, userId))
          .update({'active': false, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('[TokenBackend] Failed to delete token: $e');
    }
  }

  /// Stable document id: combines userId + token hash.
  /// Avoids creating duplicate docs on token refresh.
  String _docId(String token, String userId) =>
      '${userId}_${token.hashCode.abs()}';
}
