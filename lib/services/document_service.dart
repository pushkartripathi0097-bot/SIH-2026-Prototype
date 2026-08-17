import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

class DocumentService {
  DocumentService._();
  static final DocumentService instance = DocumentService._();

  static const requiredTypes = [
    'Aadhaar card',
    'Latest marksheet',
    'Income certificate',
  ];

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> studentDocuments(String uid) =>
      _db.collection('students').doc(uid).collection('documents').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> pendingDocuments() => _db
      .collectionGroup('documents')
      .where('status', isEqualTo: 'pending')
      .snapshots();

  Future<void> chooseAndUpload({
    required String userId,
    required String documentType,
  }) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (result == null) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) throw StateError('Could not read the selected file.');

    final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path =
        'students/$userId/documents/${DateTime.now().millisecondsSinceEpoch}_$safeName';
    final reference = _storage.ref(path);
    await reference.putData(
        bytes, SettableMetadata(contentType: _contentType(file.extension)));
    final downloadUrl = await reference.getDownloadURL();
    await _db
        .collection('students')
        .doc(userId)
        .collection('documents')
        .doc(_documentId(documentType))
        .set({
      'studentId': userId,
      'type': documentType,
      'fileName': file.name,
      'fileUrl': downloadUrl,
      'storagePath': path,
      'sizeBytes': file.size,
      'status': 'pending',
      'uploadedAt': FieldValue.serverTimestamp(),
      'reviewedAt': null,
      'reviewNote': null,
    }, SetOptions(merge: true));
  }

  Future<void> reviewDocument({
    required String studentId,
    required String documentType,
    required String status,
    String? note,
  }) {
    return _db
        .collection('students')
        .doc(studentId)
        .collection('documents')
        .doc(_documentId(documentType))
        .update({
      'status': status,
      'reviewNote': note,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
  }

  static String _documentId(String type) =>
      type.toLowerCase().replaceAll(' ', '_');

  static String _contentType(String? extension) =>
      switch (extension?.toLowerCase()) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      };
}
