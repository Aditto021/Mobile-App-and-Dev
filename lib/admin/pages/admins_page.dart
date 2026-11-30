/// MODULE: Admins page — who can use this dashboard. The owner account is
/// always an admin; others are added from the Customers page and can be
/// removed here (never yourself).
///
/// Contains: AdminsPage.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../data/admin_data.dart';
import '../data/admin_repository.dart';
import '../widgets/admin_widgets.dart';

class AdminsPage extends StatelessWidget {
  final AdminData data;
  const AdminsPage({super.key, required this.data});

  Future<void> _remove(BuildContext context, AdminUser a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Remove admin?'),
        content: Text(
          '${a.name.isEmpty ? a.email : a.name} keeps their shop account but '
          'can no longer open this dashboard.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await data.repo.removeAdmin(a.uid);
      if (context.mounted) adminToast(context, 'Admin access removed.');
    } catch (e) {
      if (context.mounted) adminToast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = data.repo.auth.currentUser?.uid;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Admins',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'To add someone, ask them to sign up in the app, then use '
            '"Make admin" on the Customers page.',
            style: TextStyle(color: AppColors.textDim),
          ),
          const SizedBox(height: 20),
          Panel(
            child: Column(
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.gold,
                    child: Icon(Icons.star, color: Colors.black87),
                  ),
                  title: Text('Shop owner'),
                  subtitle: Text(AdminRepository.ownerEmail),
                  trailing: Chip(label: Text('Always admin')),
                ),
                for (final a in data.admins) ...[
                  const Divider(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.violet,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(a.name.isEmpty ? '(no name)' : a.name),
                    subtitle: Text(
                      a.email.endsWith('@phone.feriwala.app')
                          ? a.email.split('@').first
                          : a.email,
                    ),
                    trailing: a.uid == me
                        ? const Chip(label: Text('You'))
                        : TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.rose,
                            ),
                            onPressed: () => _remove(context, a),
                            icon: const Icon(Icons.person_remove_outlined),
                            label: const Text('Remove'),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
