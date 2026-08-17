import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.onSignedIn});
  final Future<void> Function(User user) onSignedIn;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController(text: '+91');
  final _otp = TextEditingController();
  bool _isRegistering = false;
  bool _otpSent = false;
  bool _loading = false;
  String? _verificationId;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _complete(User? user) async {
    if (user == null) return;
    await widget.onSignedIn(user);
  }

  Future<void> _emailLogin() async {
    await _run(() async {
      final result = _isRegistering
          ? await AuthService.instance.registerWithEmail(
              name: _name.text,
              email: _email.text,
              password: _password.text,
            )
          : await AuthService.instance.signInWithEmail(
              email: _email.text,
              password: _password.text,
            );
      await _complete(result.user);
    });
  }

  Future<void> _googleLogin() async {
    await _run(() async {
      final result = await AuthService.instance.signInWithGoogle();
      await _complete(result.user);
    });
  }

  Future<void> _phoneLogin() async {
    if (_otpSent) {
      await _run(() async {
        final result = await AuthService.instance.verifyPhoneOtp(
          verificationId: _verificationId!,
          smsCode: _otp.text.trim(),
        );
        await _complete(result.user);
      });
      return;
    }
    await _run(() async {
      await AuthService.instance.requestPhoneOtp(
        phoneNumber: _phone.text.trim(),
        onCodeSent: (verificationId) {
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _otpSent = true;
            });
          }
        },
      );
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = error.message ?? error.code);
    } catch (error) {
      if (mounted) {
        final message = error.toString().toLowerCase();
        setState(() {
          _error = message.contains('configuration')
              ? 'Google Sign-In needs Firebase Android configuration. Add the app SHA fingerprints in Firebase Console, download a new google-services.json, then rebuild.'
              : 'Could not complete sign in. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.school_rounded,
                            size: 48, color: Color(0xff075e54)),
                        const SizedBox(height: 12),
                        Text('Welcome to ScholarSetu',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text(
                            'Sign in to save scholarships and track applications.',
                            textAlign: TextAlign.center),
                        const SizedBox(height: 22),
                        if (_isRegistering)
                          TextField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                  labelText: 'Full name')),
                        if (_isRegistering) const SizedBox(height: 10),
                        TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                                labelText: 'Email address')),
                        const SizedBox(height: 10),
                        TextField(
                            controller: _password,
                            obscureText: true,
                            decoration: InputDecoration(
                                labelText: 'Password',
                                helperText: _isRegistering
                                    ? 'At least 6 characters'
                                    : null)),
                        const SizedBox(height: 14),
                        FilledButton(
                            onPressed: _loading ? null : _emailLogin,
                            child: Text(_isRegistering
                                ? 'Create account'
                                : 'Sign in with email')),
                        TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(
                                    () => _isRegistering = !_isRegistering),
                            child: Text(_isRegistering
                                ? 'Already have an account? Sign in'
                                : 'New student? Create an account')),
                        const Divider(height: 28),
                        OutlinedButton.icon(
                            onPressed: _loading ? null : _googleLogin,
                            icon: const Icon(Icons.g_mobiledata, size: 28),
                            label: const Text('Continue with Google')),
                        const SizedBox(height: 8),
                        TextField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                                labelText: 'Phone number',
                                hintText: '+91 98765 43210')),
                        if (_otpSent) ...[
                          const SizedBox(height: 8),
                          TextField(
                              controller: _otp,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: '6-digit OTP'))
                        ],
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                            onPressed: _loading ? null : _phoneLogin,
                            icon: const Icon(Icons.sms_outlined),
                            label: Text(_otpSent ? 'Verify OTP' : 'Send OTP')),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red))
                        ],
                        if (_loading)
                          const Padding(
                              padding: EdgeInsets.only(top: 16),
                              child:
                                  Center(child: CircularProgressIndicator())),
                      ]),
                ),
              ),
            ),
          ),
        ),
      );
}
