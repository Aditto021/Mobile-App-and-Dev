/// MODULE: Customers page — everyone with a shop account: contact,
/// address, orders and total spent; make a customer an admin.
///
/// Contains: CustomersPage.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../data/admin_data.dart';
import '../data/admin_repository.dart';
import '../widgets/admin_widgets.dart';
import 'orders_page.dart';

class CustomersPage extends StatefulWidget {
  final AdminData data;
  const CustomersPage({super.key, required this.data});

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String query = '';

  /// Phone sign-ups use a stand-in email; show the phone number instead.
  static String contact(String email) =>
      email.endsWith('@phone.feriwala.app') ? email.split('@').first : email;

  Future<void> _makeAdmin(Customer c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Make admin?'),
        content: Text(
          '${c.name.isEmpty ? contact(c.email) : c.name} will be able to '
          'sign in to this dashboard and manage orders, products, customers '
          'and admins.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Make admin'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.data.repo.addAdmin(c);
      if (mounted) adminToast(context, 'Admin access given.');
    } catch (e) {
      if (mounted) adminToast(context, errorText(e), error: true);
    }
  }

  void _showOrders(Customer c) {
    final orders = widget.data.ordersOf(c.uid);
    showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(c.name.isEmpty ? contact(c.email) : c.name),
        content: SizedBox(
          width: 560,
          child: orders.isEmpty
              ? const Text('No orders yet.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final o in orders)
                      OrderTile(order: o, data: widget.data),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final q = query.toLowerCase();
        final shown = [
          for (final c in data.customers)
            if (q.isEmpty ||
                c.name.toLowerCase().contains(q) ||
                c.email.toLowerCase().contains(q) ||
                c.address.toLowerCase().contains(q))
              c,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customers (${data.customers.length})',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search name, email, phone or address',
                    ),
                    onChanged: (v) => setState(() => query = v.trim()),
                  ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const AdminMessage(
                      Icons.people_outline,
                      'No customers yet. Accounts appear here when shoppers '
                      'sign up in the app.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final c = shown[i];
                        final orders = data.ordersOf(c.uid);
                        final spent = orders
                            .where((o) => o.countsAsSale)
                            .fold(0, (s, o) => s + o.total);
                        final admin = data.isAdmin(c.uid);
                        return Card(
                          color: AppColors.glassFill,
                          elevation: 0,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: AppColors.glassBorder),
                          ),
                          child: ListTile(
                            onTap: () => _showOrders(c),
                            leading: CircleAvatar(
                              backgroundColor: AppColors.violet,
                              child: Text(
                                (c.name.isEmpty ? '?' : c.name[0])
                                    .toUpperCase(),
                              ),
                            ),
                            title: Text(
                              c.name.isEmpty ? '(no name)' : c.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              [
                                contact(c.email),
                                if (c.address.isNotEmpty) c.address,
                                if (c.joined != null)
                                  'joined ${shortDate(c.joined!)}',
                              ].join('  ·  '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Wrap(
                              spacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      taka(spent),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      plural(orders.length, 'order'),
                                      style: const TextStyle(
                                        color: AppColors.textFaint,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                admin
                                    ? const Chip(label: Text('Admin'))
                                    : IconButton(
                                        tooltip: 'Make admin',
                                        icon: const Icon(
                                          Icons.admin_panel_settings_outlined,
                                        ),
                                        onPressed: () => _makeAdmin(c),
                                      ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
