import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:track_mate/firebase_options.dart';

class FirebaseDatabaseService {
  FirebaseDatabaseService._();
  static final FirebaseDatabaseService instance = FirebaseDatabaseService._();

  static const List<String> allCollections = [
    'CATEGORY',
    'EXPENSE',
    'BUDGET',
    'INCOME',
    'ACCOUNTS',
    'WORKOUT',
    'WORKOUT_LOG',
    'exercises',
    'workouts',
    'workout_details',
    'workout_rewards',
    'DIARY_ENTRY',
    'QUICK_NOTE',
    'REMINDER',
    'RECYCLE_BIN',
  ];

  FirebaseFirestore get firestore => FirebaseFirestore.instance;

  String? get maybeUid => FirebaseAuth.instance.currentUser?.uid;

  String get currentUid {
    final uid = maybeUid;
    if (uid == null || uid.isEmpty) {
      throw StateError('No authenticated user signed in.');
    }
    return uid;
  }

  DocumentReference<Map<String, dynamic>> get userDoc =>
      firestore.collection('users').doc(currentUid);

  CollectionReference<Map<String, dynamic>> collection(String name) =>
      userDoc.collection(name);

  DocumentReference<Map<String, dynamic>> get _countersDoc =>
      userDoc.collection('_meta').doc('counters');

  /// Generates a sequential positive integer ID for the given collection.
  /// Preserves the exact integer-keyed schema of the app across Firestore.
  Future<int> nextId(String collectionName) async {
    try {
      return await firestore.runTransaction<int>((txn) async {
        final snap = await txn.get(_countersDoc);
        final current =
            (snap.data()?[collectionName] as num?)?.toInt() ?? 0;
        final next = current + 1;
        txn.set(
          _countersDoc,
          {collectionName: next},
          SetOptions(merge: true),
        );
        return next;
      });
    } catch (_) {
      // Offline / fallback: use a 31-bit safe positive integer.
      return DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;
    }
  }

  /// Ensures user profile document and default categories & exercises exist.
  Future<void> ensureUserSeeded({User? user}) async {
    final activeUser = user ?? FirebaseAuth.instance.currentUser;
    if (activeUser == null) return;

    try {
      final uDoc = firestore.collection('users').doc(activeUser.uid);
      await uDoc
          .set(
            {
              'uid': activeUser.uid,
              'email': activeUser.email ?? '',
              'displayName': activeUser.displayName ?? '',
              'updatedAt': DateTime.now().toIso8601String(),
            },
            SetOptions(merge: true),
          )
          .timeout(const Duration(seconds: 4));

      await _seedDefaultCategoriesIfEmpty(uDoc)
          .timeout(const Duration(seconds: 4));
      await _seedDefaultExercisesIfEmpty(uDoc)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Do not block app startup if Firestore is offline or not yet provisioned.
    }
  }

  Future<void> _seedDefaultCategoriesIfEmpty(
    DocumentReference<Map<String, dynamic>> uDoc,
  ) async {
    final categCol = uDoc.collection('CATEGORY');
    final existing = await categCol.limit(1).get();
    if (existing.docs.isNotEmpty) return;

    const categories = <String>[
      'Food',
      'Transportation',
      'Entertainment',
      'Shopping',
      'Healthcare',
      'Education',
      'Bills & Utilities',
      'Rent',
      'Investments',
      'Travel',
      'Personal Care',
      'Subscriptions',
      'Others',
      'Savings',
      'No Expense Added',
    ];

    final batch = firestore.batch();
    for (int i = 0; i < categories.length; i++) {
      final id = i + 1;
      batch.set(categCol.doc(id.toString()), {
        'CATEG_ID': id,
        'CATEG_NAME': categories[i],
      });
    }
    batch.set(
      uDoc.collection('_meta').doc('counters'),
      {'CATEGORY': categories.length},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> _seedDefaultExercisesIfEmpty(
    DocumentReference<Map<String, dynamic>> uDoc,
  ) async {
    final exCol = uDoc.collection('exercises');
    final existing = await exCol.limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final nowIso = DateTime.now().toIso8601String();
    const defaults = <(String, String)>[
      ('Jumping Jacks', 'Cardio'),
      ('Running', 'Cardio'),
      ('Walking', 'Cardio'),
      ('Weight Lifting', 'Chest'),
      ('Push-ups', 'Chest'),
      ('Squats', 'Legs'),
      ('Plank', 'Abs'),
      ('Cycling', 'Cardio'),
      ('Skipping', 'Cardio'),
      ('Sit-ups', 'Abs'),
      ('Yoga', 'Other'),
    ];

    final batch = firestore.batch();
    for (int i = 0; i < defaults.length; i++) {
      final id = i + 1;
      batch.set(exCol.doc(id.toString()), {
        'id': id,
        'name': defaults[i].$1,
        'category': defaults[i].$2,
        'is_custom': 0,
        'created_at': nowIso,
      });
    }
    batch.set(
      uDoc.collection('_meta').doc('counters'),
      {'exercises': defaults.length},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Clears all Firestore collections for the currently signed-in user.
  Future<void> clearAllUserData() async {
    if (maybeUid == null) return;
    for (final colName in allCollections) {
      await _deleteCollection(collection(colName));
    }
    await _countersDoc.delete();
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> col,
  ) async {
    const batchSize = 400;
    while (true) {
      final snap = await col.limit(batchSize).get();
      if (snap.docs.isEmpty) break;
      final batch = firestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (snap.docs.length < batchSize) break;
    }
  }
}

Future<bool> checkDatabaseExists() async {
  return FirebaseAuth.instance.currentUser != null;
}

Future<void> initDatabase() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (FirebaseAuth.instance.currentUser != null) {
    // Run seeding in the background so runApp() is never blocked on startup.
    FirebaseDatabaseService.instance.ensureUserSeeded();
  }
}

Future<void> resetDatabase() async {
  await FirebaseDatabaseService.instance.clearAllUserData();
}
