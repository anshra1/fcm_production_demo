import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

abstract class UnreadCounterDataSource {
  Stream<int> watchCount(String userId);
  Future<void> clear();
}

class UnreadCounterDataSourceImpl implements UnreadCounterDataSource {
  UnreadCounterDataSourceImpl({
    required FirebaseFirestore firestore,
    required FirebaseFunctions functions,
  })  : _firestore = firestore,
        _functions = functions;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  @override
  Stream<int> watchCount(String userId) {
    return _firestore
        .collection('user_unread_counts')
        .doc(userId)
        .snapshots()
        .map((snap) => (snap.data()?['count'] as int?) ?? 0);
  }

  @override
  Future<void> clear() async {
    await _functions.httpsCallable('clearUnreadCount').call();
  }
}
