/// MODULE: Admin app — theme, the sign-in gate (signed out → sign-in page,
/// signed in but not an admin → refusal, admin → dashboard).
///
/// Contains: AdminApp, AdminGate, _NotAdmin.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'admin_shell.dart';
import 'data/admin_repository.dart';
import 'pages/sign_in_page.dart';

class AdminApp extends StatelessWidget {
  final AdminRepository? repository;
  const AdminApp({super.key, this.repository});

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.dark;
    return MaterialApp(
      title: 'feriWala Admin',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: AppColors.void0,
        canvasColor: AppColors.void1,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.glassFill,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.glassBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.glassBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.violetLight),
          ),
        ),
      ),
      home: AdminGate(repository: repository ?? AdminRepository()),
    );
  }
}

class AdminGate extends StatelessWidget {
  final AdminRepository repository;
  const AdminGate({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: repository.auth.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = snap.data;
        if (user == null) return SignInPage(auth: repository.auth);
        return FutureBuilder<bool>(
          key: ValueKey(user.uid),
          future: repository.isAdmin(),
          builder: (context, admin) {
            if (!admin.hasData) return const _Loading();
            if (!admin.data!) return _NotAdmin(repository.auth);
            return AdminShell(repository: repository);
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: CircularProgressIndicator()),
  );
}

class _NotAdmin extends StatelessWidget {
  final FirebaseAuth auth;
  const _NotAdmin(this.auth);

  @override
  Widget build(BuildContext context) {
    final who = auth.currentUser?.email ?? 'This account';
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48, color: AppColors.rose),
                const SizedBox(height: 16),
                const Text(
                  'No admin access',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  '$who is a shopper account. Ask the shop owner to make '
                  'you an admin from the Customers page, then sign in again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textDim),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: auth.signOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
