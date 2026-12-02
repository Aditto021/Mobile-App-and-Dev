/// MODULE: Admin shell — the dashboard frame: side rail on wide screens,
/// drawer on phones, and the five pages (overview, orders, products,
/// customers, admins). Owns the live AdminData store.
///
/// Contains: AdminShell, AdminPage.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/models/models.dart';
import 'data/admin_data.dart';
import 'data/admin_repository.dart';
import 'pages/admins_page.dart';
import 'pages/customers_page.dart';
import 'pages/orders_page.dart';
import 'pages/overview_page.dart';
import 'pages/products_page.dart';

enum AdminPage {
  overview('Overview', Icons.dashboard_outlined, Icons.dashboard),
  orders('Orders', Icons.receipt_long_outlined, Icons.receipt_long),
  products('Products', Icons.inventory_2_outlined, Icons.inventory_2),
  customers('Customers', Icons.people_outline, Icons.people),
  admins('Admins', Icons.admin_panel_settings_outlined,
      Icons.admin_panel_settings);

  const AdminPage(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class AdminShell extends StatefulWidget {
  final AdminRepository repository;
  const AdminShell({super.key, required this.repository});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late final AdminData data = AdminData(widget.repository);
  AdminPage page = AdminPage.overview;

  /// Orders page filter, set when another page links to it.
  OrderStatus? orderFilter;

  @override
  void dispose() {
    data.dispose();
    super.dispose();
  }

  void go(AdminPage p, {OrderStatus? filter}) => setState(() {
    page = p;
    orderFilter = filter;
  });

  Widget _body() => switch (page) {
    AdminPage.overview => OverviewPage(data: data, go: go),
    AdminPage.orders => OrdersPage(
      key: ValueKey(orderFilter),
      data: data,
      initialFilter: orderFilter,
    ),
    AdminPage.products => ProductsPage(data: data),
    AdminPage.customers => CustomersPage(data: data),
    AdminPage.admins => AdminsPage(data: data),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final extended = MediaQuery.sizeOf(context).width >= 1200;
    final email = widget.repository.auth.currentUser?.email ?? '';

    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final waiting = data.count(OrderStatus.placed);
        Widget badge(AdminPage p, IconData icon) =>
            p == AdminPage.orders && waiting > 0
            ? Badge(label: Text('$waiting'), child: Icon(icon))
            : Icon(icon);

        final signOut = IconButton(
          tooltip: 'Sign out ($email)',
          icon: const Icon(Icons.logout),
          onPressed: widget.repository.auth.signOut,
        );

        final content = Column(
          children: [
            if (data.error != null)
              MaterialBanner(
                backgroundColor: AppColors.rose.withValues(alpha: 0.18),
                content: Text(
                  'Live updates stopped: ${data.error}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  TextButton(
                    onPressed: widget.repository.auth.signOut,
                    child: const Text('Sign in again'),
                  ),
                ],
              ),
            Expanded(child: _body()),
          ],
        );

        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  extended: extended,
                  backgroundColor: AppColors.surface,
                  selectedIndex: page.index,
                  onDestinationSelected: (i) => go(AdminPage.values[i]),
                  leading: _Brand(showName: extended),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: signOut,
                      ),
                    ),
                  ),
                  destinations: [
                    for (final p in AdminPage.values)
                      NavigationRailDestination(
                        icon: badge(p, p.icon),
                        selectedIcon: badge(p, p.selectedIcon),
                        label: Text(p.label),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: AppColors.glassBorder),
                Expanded(child: content),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            title: Text(page.label),
            actions: [signOut],
          ),
          drawer: NavigationDrawer(
            backgroundColor: AppColors.surface,
            selectedIndex: page.index,
            onDestinationSelected: (i) {
              Navigator.pop(context);
              go(AdminPage.values[i]);
            },
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: _Brand(),
              ),
              for (final p in AdminPage.values)
                NavigationDrawerDestination(
                  icon: badge(p, p.icon),
                  selectedIcon: badge(p, p.selectedIcon),
                  label: Text(p.label),
                ),
            ],
          ),
          body: content,
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  final bool showName;
  const _Brand({this.showName = true});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/brand/icon.png',
            width: 36,
            height: 36,
            errorBuilder: (_, _, _) =>
                Icon(Icons.storefront, color: AppColors.primaryLight),
          ),
        ),
        if (showName) ...[
          const SizedBox(width: 10),
          const Text(
            'feriWala Admin',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ],
      ],
    ),
  );
}
