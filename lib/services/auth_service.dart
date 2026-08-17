import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firestore_service.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  ConfirmationResult? _webPhoneConfirmation;
  bool _googleInitialized = false;

  Stream<User?> get authState => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await _createStudentRecord(credential.user);
    return credential;
  }

  Future<UserCredential> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.updateDisplayName(name.trim());
    await _createStudentRecord(credential.user);
    return credential;
  }

  Future<UserCredential> signInWithGoogle() async {
    if (kIsWeb) {
      final credential = await _auth.signInWithPopup(GoogleAuthProvider());
      await _createStudentRecord(credential.user);
      return credential;
    }

    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final credential = GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
    final result = await _auth.signInWithCredential(credential);
    await _createStudentRecord(result.user);
    return result;
  }

  Future<void> requestPhoneOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
  }) async {
    if (kIsWeb) {
      _webPhoneConfirmation = await _auth.signInWithPhoneNumber(phoneNumber);
      onCodeSent('web-confirmation');
      return;
    }

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: (credential) async {
        final result = await _auth.signInWithCredential(credential);
        await _createStudentRecord(result.user);
      },
      verificationFailed: (error) => throw error,
      codeSent: (verificationId, _) => onCodeSent(verificationId),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<UserCredential> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    final result = kIsWeb
        ? await _webPhoneConfirmation!.confirm(smsCode)
        : await _auth.signInWithCredential(PhoneAuthProvider.credential(
            verificationId: verificationId,
            smsCode: smsCode,
          ));
    await _createStudentRecord(result.user);
    return result;
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> _createStudentRecord(User? user) async {
    if (user == null) return;
    try {
      await FirestoreService.instance.ensureStudent(user);
    } catch (error) {
      debugPrint('Student profile creation failed: $error');
    }
  }
}
