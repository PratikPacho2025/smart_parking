import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class UserProfileService {
  UserProfileService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  Future<void> ensureUserProfile({required User user}) async {
    if (!_firebaseReady) {
      return;
    }

    final doc = _firestore.collection('users').doc(user.uid);
    final now = FieldValue.serverTimestamp();

    await doc.set({
      'uid': user.uid,
      'email': user.email,
      'displayName': _buildDisplayName(user),
      'role': 'operator',
      'createdAt': now,
      'updatedAt': now,
      'lastSeenAt': now,
      'profileVersion': 1,
    }, SetOptions(merge: true));
  }

  Future<void> logUserAction({
    required String action,
    Map<String, dynamic>? metadata,
  }) async {
    if (!_firebaseReady) {
      return;
    }

    final user = _auth.currentUser;
    if (user == null) {
      return;
    }

    final userRef = _firestore.collection('users').doc(user.uid);
    final activityRef = userRef.collection('activity').doc();

    await _firestore.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        tx.set(userRef, {
          'uid': user.uid,
          'email': user.email,
          'displayName': _buildDisplayName(user),
          'role': 'operator',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastSeenAt': FieldValue.serverTimestamp(),
          'profileVersion': 1,
        }, SetOptions(merge: true));
      }

      tx.set(activityRef, {
        'action': action,
        'metadata': metadata ?? <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
        'actorUid': user.uid,
        'actorEmail': user.email,
      });

      tx.set(userRef, {
        'lastAction': action,
        'lastSeenAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'profileVersion': FieldValue.increment(1),
      }, SetOptions(merge: true));
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>>? watchCurrentUserProfile() {
    if (!_firebaseReady) {
      return null;
    }

    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }

    return _firestore.collection('users').doc(user.uid).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>? watchRecentActivity({int limit = 10}) {
    if (!_firebaseReady) {
      return null;
    }

    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('activity')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  String _buildDisplayName(User user) {
    if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }

    final email = user.email ?? 'user';
    final prefix = email.split('@').first;
    return prefix.replaceAll('.', ' ').replaceAll('_', ' ');
  }
}
