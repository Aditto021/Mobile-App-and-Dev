/// MODULE: Orders page — every shopper's orders, live. Filter by status,
/// search by order id / name / email / phone / address, open an order to
/// confirm, ship, deliver or cancel it (a cancel restocks the items).
///
/// Contains: OrdersPage, OrderTile, showOrderDetail, _OrderDetail.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../data/admin_data.dart';
import '../data/admin_repository.dart';
import '../widgets/admin_widgets.dart';

class OrdersPage extends StatefulWidget {
  final AdminData data;
  final OrderStatus? initialFilter;
  const OrdersPage({super.key, required this.data, this.initialFilter});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late OrderStatus? filter = widget.initialFilter;
  String query = '';

  bool _matches(AdminOrder o) {
    if (filter != null && o.status != filter) return false;
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return o.id.toLowerCase().contains(q) ||
        o.customerName.toLowerCase().contains(q) ||
        o.customerEmail.toLowerCase().contains(q) ||
        o.order.address.toLowerCase().contains(q) ||
        o.order.payment.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        if (!data.ordersLoaded) {
          return const Center(child: CircularProgressIndicator());
        }
        final shown = data.orders.where(_matches).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Orders',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search order id, customer, phone or address',
                    ),
                    onChanged: (v) => setState(() => query = v.trim()),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _chip('All', data.orders.length, filter == null,
                            () => setState(() => filter = null)),
                        for (final s in OrderStatus.values)
                          _chip(s.label, data.count(s), filter == s,
                              () => setState(() => filter = s)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? AdminMessage(
                      Icons.receipt_long_outlined,
                      data.orders.isEmpty
                          ? 'No orders yet.'
                          : 'No orders match this filter.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: shown.length,
                      itemBuilder: (_, i) =>
                          OrderTile(order: shown[i], data: data),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _chip(String label, int n, bool selected, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text('$label  $n'),
          selected: selected,
          onSelected: (_) => onTap(),
        ),
      );
}

/// One order row; tapping opens the detail dialog.
class OrderTile extends StatelessWidget {
  final AdminOrder order;
  final AdminData data;
  const OrderTile({super.key, required this.order, required this.data});

  @override
  Widget build(BuildContext context) {
    final o = order;
    final who = o.customerName.isNotEmpty
        ? o.customerName
        : (o.customerEmail.isNotEmpty ? o.customerEmail : 'Customer');
    return Card(
      color: AppColors.glassFill,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.glassBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showOrderDetail(context, o, data),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${o.id}  ·  $who',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${shortDate(o.date)}  ·  ${plural(o.items, 'item')}  ·  '
                      '${o.order.payment}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                taka(o.total),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 12),
              StatusChip(o.status),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showOrderDetail(
  BuildContext context,
  AdminOrder order,
  AdminData data,
) => showDialog<void>(
  context: context,
  builder: (_) => _OrderDetail(id: order.id, path: order.ref.path, data: data),
);

/// Order detail; re-reads the order from the live list so it updates when
/// the status changes (here or on another admin's screen).
class _OrderDetail extends StatefulWidget {
  final String id;
  final String path;
  final AdminData data;
  const _OrderDetail({required this.id, required this.path, required this.data});

  @override
  State<_OrderDetail> createState() => _OrderDetailState();
}

class _OrderDetailState extends State<_OrderDetail> {
  bool busy = false;

  Future<void> _move(AdminOrder o, OrderStatus to) async {
    String? note;
    if (to == OrderStatus.cancelled) {
      final reason = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Cancel ${o.id}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The items go back into stock and the shopper sees the order '
                'as cancelled.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reason,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Reason (shown to the team)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep order'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Cancel order'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      note = reason.text.trim().isEmpty ? null : reason.text.trim();
    }
    setState(() => busy = true);
    try {
      await widget.data.repo.setStatus(o, to, note: note);
      if (mounted) adminToast(context, '${o.id} is now ${to.label.toLowerCase()}.');
    } catch (e) {
      if (mounted) adminToast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  static String _verb(OrderStatus s) => switch (s) {
    OrderStatus.confirmed => 'Confirm order',
    OrderStatus.shipped => 'Mark shipped',
    OrderStatus.delivered => 'Mark delivered',
    OrderStatus.cancelled => 'Cancel order',
    OrderStatus.placed => 'Placed',
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.data,
      builder: (context, _) {
        final o = widget.data.orders
            .where((x) => x.ref.path == widget.path)
            .firstOrNull;
        if (o == null) {
          return AlertDialog(
            title: Text(widget.id),
            content: const Text('This order is no longer available.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          );
        }
        final flowIndex = OrderStatus.flow.indexOf(o.status);
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Order ${o.id}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusChip(o.status),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  Text(
                    'Placed ${shortDate(o.date)}',
                    style: const TextStyle(color: AppColors.textDim),
                  ),
                  const SizedBox(height: 16),
                  // Progress through placed → confirmed → shipped → delivered.
                  Row(
                    children: [
                      for (var i = 0; i < OrderStatus.flow.length; i++) ...[
                        Icon(
                          i <= flowIndex
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 18,
                          color: o.status == OrderStatus.cancelled
                              ? AppColors.textFaint
                              : i <= flowIndex
                              ? statusColor(OrderStatus.flow[i])
                              : AppColors.textFaint,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            OrderStatus.flow[i].label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        if (i < OrderStatus.flow.length - 1)
                          const Expanded(child: Divider(indent: 6, endIndent: 6)),
                      ],
                    ],
                  ),
                  const Divider(),
                  _section('Customer'),
                  _line(Icons.person_outline,
                      o.customerName.isEmpty ? '—' : o.customerName),
                  if (o.customerEmail.isNotEmpty)
                    _line(Icons.alternate_email, _contact(o.customerEmail)),
                  _line(Icons.location_on_outlined, o.order.address),
                  _line(Icons.payments_outlined, o.order.payment),
                  const Divider(),
                  _section('Items'),
                  for (final l in o.order.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${l.qty} × ${l.title}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(taka(l.price * l.qty)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  _sum('Subtotal', taka(o.subtotal)),
                  _sum('Delivery', o.delivery == 0 ? 'Free' : taka(o.delivery)),
                  if (o.discount > 0)
                    _sum(
                      'Discount${o.coupon == null ? '' : ' (${o.coupon})'}',
                      '− ${taka(o.discount)}',
                    ),
                  _sum('Total', taka(o.total), bold: true),
                  if (o.handledBy != null || o.statusNote != null) ...[
                    const Divider(),
                    _section('Last update'),
                    if (o.updatedAt != null)
                      _line(Icons.schedule, shortDate(o.updatedAt!)),
                    if (o.handledBy != null)
                      _line(Icons.badge_outlined, 'By ${o.handledBy}'),
                    if (o.statusNote != null)
                      _line(Icons.sticky_note_2_outlined, o.statusNote!),
                  ],
                  if (o.nextSteps.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final s in o.nextSteps)
                          s == OrderStatus.cancelled
                              ? OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.rose,
                                  ),
                                  onPressed: busy ? null : () => _move(o, s),
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: Text(_verb(s)),
                                )
                              : FilledButton.icon(
                                  onPressed: busy ? null : () => _move(o, s),
                                  icon: busy
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.check),
                                  label: Text(_verb(s)),
                                ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Phone sign-ups use a stand-in email; show the phone number instead.
  static String _contact(String email) =>
      email.endsWith('@phone.feriwala.app') ? email.split('@').first : email;

  Widget _section(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      t,
      style: const TextStyle(
        color: AppColors.textFaint,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textDim),
        const SizedBox(width: 10),
        Expanded(child: SelectableText(text)),
      ],
    ),
  );

  Widget _sum(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? AppColors.text : AppColors.textDim,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            fontSize: bold ? 16 : 14,
          ),
        ),
      ],
    ),
  );
}
