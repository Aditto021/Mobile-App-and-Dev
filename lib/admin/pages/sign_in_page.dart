/// MODULE: Admin sign-in — email (or shop phone number) and password,
/// checked by Firebase Authentication.
///
/// Contains: SignInPage.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/firebase/firebase_shop_api.dart';

class SignInPage extends StatefulWidget {
  final FirebaseAuth auth;
  const SignInPage({super.key, required this.auth});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final login = _login.text.trim();
    if (login.isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your email or phone and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signInWithEmailAndPassword(
        email: FirebaseShopApi.authEmailFor(login),
        password: _password.text,
      );
    } on FirebaseAuthException catch (e) {
      setState(
        () => _error = switch (e.code) {
          'invalid-credential' ||
          'wrong-password' ||
          'user-not-found' ||
          'invalid-email' => 'Wrong email/phone or password.',
          'too-many-requests' => 'Too many tries. Wait a minute.',
          'network-request-failed' => 'No internet connection.',
          _ => e.message ?? 'Could not sign in.',
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Emails a link to set a new password (real email addresses only).
  Future<void> _forgot() async {
    final login = _login.text.trim();
    if (!login.contains('@') || login.endsWith('@phone.feriwala.app')) {
      setState(() => _error = 'Type your email address above first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await widget.auth.sendPasswordResetEmail(email: login);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'too-many-requests') {
        setState(() => _error = 'Too many tries. Wait a minute.');
        return;
      }
      // Other errors (e.g. unknown email) get the same answer, so the page
      // does not reveal which emails have accounts.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) {
      setState(
        () => _info =
            'If $login has an account, a link to set a new password is on '
            'its way. Check the inbox and spam folder.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -0.8),
            radius: 1.4,
            colors: [Color(0xFF2A2050), AppColors.void0],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.void2,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.glassBorder),
                ),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Image.asset(
                          'assets/brand/icon.png',
                          height: 56,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.storefront,
                            size: 48,
                            color: AppColors.violetLight,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'feriWala Admin',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Orders, products and customers',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textDim),
                      ),
                      const SizedBox(height: 28),
                      TextField(
                        controller: _login,
                        autofillHints: const [AutofillHints.email],
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Email or phone',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _password,
                        obscureText: _hide,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _hide ? 'Show password' : 'Hide password',
                            icon: Icon(
                              _hide ? Icons.visibility : Icons.visibility_off,
                            ),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : _forgot,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      if (_info != null)
                        Text(
                          _info!,
                          style: const TextStyle(color: AppColors.mint),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppColors.rose),
                        ),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
