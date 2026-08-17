import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get students =>
      _db.collection('students');
  CollectionReference<Map<String, dynamic>> get scholarships =>
      _db.collection('scholarships');

  Future<void> ensureStudent(User user) {
    return students.doc(user.uid).set({
      'uid': user.uid,
      'name': user.displayName ?? 'Student',
      'email': user.email,
      'phoneNumber': user.phoneNumber,
      'photoUrl': user.photoURL,
      'role': 'student',
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> studentProfile(String uid) =>
      students.doc(uid).snapshots();

  Future<void> updateStudentProfile(String uid, Map<String, dynamic> data) {
    return students.doc(uid).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> activeScholarships() =>
      scholarships.where('isActive', isEqualTo: true).snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> allScholarships() =>
      scholarships.orderBy('updatedAt', descending: true).snapshots();

  Future<void> saveScholarship({
    String? id,
    required Map<String, dynamic> data,
  }) {
    final document = id == null ? scholarships.doc() : scholarships.doc(id);
    return document.set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
      if (id == null) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> setScholarshipActive(String id, bool isActive) {
    return scholarships.doc(id).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> createApplication({
    required String scholarshipId,
    required String studentId,
  }) {
    return _db
        .collection('applications')
        .doc('${studentId}_$scholarshipId')
        .set({
      'scholarshipId': scholarshipId,
      'studentId': studentId,
      'status': 'saved',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateApplicationStatus({
    required String scholarshipId,
    required String studentId,
    required String status,
  }) {
    return _db
        .collection('applications')
        .doc('${studentId}_$scholarshipId')
        .set({
      'scholarshipId': scholarshipId,
      'studentId': studentId,
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> applicationsForStudent(
          String uid) =>
      _db
          .collection('applications')
          .where('studentId', isEqualTo: uid)
          .orderBy('updatedAt', descending: true)
          .snapshots();
}
