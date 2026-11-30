/// MODULE: Overview page — the shop at a glance: revenue, orders waiting
/// for confirmation, customers, low stock, a 14-day revenue chart, orders
/// by status and the newest orders.
///
/// Contains: OverviewPage, _RevenueChart, _StatusBreakdown.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../admin_shell.dart';
import '../data/admin_data.dart';
import '../widgets/admin_widgets.dart';
import 'orders_page.dart';

class OverviewPage extends StatelessWidget {
  final AdminData data;
  final void Function(AdminPage page, {OrderStatus? filter}) go;
  const OverviewPage({super.key, required this.data, required this.go});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        if (!data.ordersLoaded || !data.productsLoaded) {
          return const Center(child: CircularProgressIndicator());
        }
        final today = data.today.where((o) => o.countsAsSale);
        final todayTotal = today.fold(0, (s, o) => s + o.total);
        final waiting = data.count(OrderStatus.placed);
        final low = data.lowStockProducts;

        return LayoutBuilder(
          builder: (context, box) {
            final cols = box.maxWidth >= 1100
                ? 4
                : box.maxWidth >= 640
                ? 2
                : 1;
            final gap = 16.0;
            final cardW = (box.maxWidth - 48 - gap * (cols - 1)) / cols;
            final twoCol = box.maxWidth >= 1000;

            final stats = [
              StatCard(
                icon: Icons.payments_outlined,
                label: 'Revenue (not cancelled)',
                value: taka(data.revenue),
                hint: 'Today ${taka(todayTotal)}',
                color: AppColors.mint,
              ),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => go(AdminPage.orders, filter: OrderStatus.placed),
                child: StatCard(
                  icon: Icons.notifications_active_outlined,
                  label: 'Waiting for confirmation',
                  value: '$waiting',
                  hint: '${data.open} open in total — tap to confirm',
                  color: AppColors.gold,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => go(AdminPage.customers),
                child: StatCard(
                  icon: Icons.people_outline,
                  label: 'Customers',
                  value: '${data.customers.length}',
                  hint: plural(data.orders.length, 'order'),
                  color: AppColors.cyan,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => go(AdminPage.products),
                child: StatCard(
                  icon: Icons.inventory_2_outlined,
                  label: 'Low on stock (≤ ${AdminData.lowStock})',
                  value: '${low.length}',
                  hint: plural(data.products.length, 'product'),
                  color: low.isEmpty ? AppColors.violetLight : AppColors.rose,
                ),
              ),
            ];

            final recent = Panel(
              title: 'Newest orders',
              trailing: TextButton(
                onPressed: () => go(AdminPage.orders),
                child: const Text('All orders'),
              ),
              child: data.orders.isEmpty
                  ? const AdminMessage(
                      Icons.receipt_long_outlined,
                      'No orders yet. They appear here the moment a shopper '
                      'checks out.',
                    )
                  : Column(
                      children: [
                        for (final o in data.orders.take(8))
                          OrderTile(order: o, data: data),
                      ],
                    ),
            );

            final lowPanel = Panel(
              title: 'Running low',
              child: low.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Every product has stock.',
                        style: TextStyle(color: AppColors.textDim),
                      ),
                    )
                  : Column(
                      children: [
                        for (final p in low.take(8))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              p.stock == 0 ? 'Sold out' : '${p.stock} left',
                              style: TextStyle(
                                color: p.stock == 0
                                    ? AppColors.rose
                                    : AppColors.gold,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
            );

            final breakdown = Panel(
              title: 'Orders by status',
              child: _StatusBreakdown(
                data: data,
                onTap: (s) => go(AdminPage.orders, filter: s),
              ),
            );

            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Text(
                  'Overview',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Live from Firebase — new orders appear without refreshing.',
                  style: TextStyle(color: AppColors.textDim),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final s in stats) SizedBox(width: cardW, child: s),
                  ],
                ),
                SizedBox(height: gap),
                Panel(
                  title: 'Revenue, last 14 days',
                  child: SizedBox(
                    height: 180,
                    child: _RevenueChart(data.dailyRevenue()),
                  ),
                ),
                SizedBox(height: gap),
                if (twoCol)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: recent),
                      SizedBox(width: gap),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [breakdown, SizedBox(height: gap), lowPanel],
                        ),
                      ),
                    ],
                  )
                else ...[
                  breakdown,
                  SizedBox(height: gap),
                  recent,
                  SizedBox(height: gap),
                  lowPanel,
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _StatusBreakdown extends StatelessWidget {
  final AdminData data;
  final ValueChanged<OrderStatus> onTap;
  const _StatusBreakdown({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final total = data.orders.length;
    return Column(
      children: [
        for (final s in OrderStatus.values)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onTap(s),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 90, child: Text(s.label)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 10,
                        value: total == 0 ? 0 : data.count(s) / total,
                        color: statusColor(s),
                        backgroundColor: AppColors.glassFill,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${data.count(s)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Simple bar chart, one bar per day; hover/long-press shows the amount.
class _RevenueChart extends StatelessWidget {
  final List<({DateTime day, int total})> days;
  const _RevenueChart(this.days);

  @override
  Widget build(BuildContext context) {
    final top = days.fold(0, (m, d) => d.total > m ? d.total : m);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final d in days)
          Expanded(
            child: Tooltip(
              message: '${d.day.day}/${d.day.month}: ${taka(d.total)}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: top == 0
                              ? 0.02
                              : (d.total / top).clamp(0.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              color: d.total == 0
                                  ? AppColors.glassFillStrong
                                  : AppColors.violetLight,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${d.day.day}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
