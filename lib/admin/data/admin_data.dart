/// MODULE: Admin live data — subscribes once to orders, products,
/// customers and admins and shares them with every dashboard page, so
/// switching pages never reloads and new orders appear instantly.
///
/// Contains: AdminData.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/models.dart';
import 'admin_repository.dart';

class AdminData extends ChangeNotifier {
  final AdminRepository repo;
  AdminData(this.repo) {
    _subs = [
      repo.orders().listen((v) {
        orders = v;
        ordersLoaded = true;
        notifyListeners();
      }, onError: _fail),
      repo.products().listen((v) {
        products = v;
        productsLoaded = true;
        notifyListeners();
      }, onError: _fail),
      repo.customers().listen((v) {
        customers = v;
        notifyListeners();
      }, onError: _fail),
      repo.admins().listen((v) {
        admins = v;
        notifyListeners();
      }, onError: _fail),
    ];
  }

  late final List<StreamSubscription<Object?>> _subs;

  List<AdminOrder> orders = const [];
  List<Product> products = const [];
  List<Customer> customers = const [];
  List<AdminUser> admins = const [];
  bool ordersLoaded = false;
  bool productsLoaded = false;
  Object? error;

  /// Stock at or below this counts as running low.
  static const lowStock = 5;

  void _fail(Object e) {
    error = e;
    notifyListeners();
  }

  // ------------------------------------------------------------ figures

  int get revenue => orders
      .where((o) => o.countsAsSale)
      .fold(0, (sum, o) => sum + o.total);

  int count(OrderStatus s) => orders.where((o) => o.status == s).length;

  /// Orders that still need someone to act on them.
  int get open => orders
      .where(
        (o) =>
            o.status != OrderStatus.delivered &&
            o.status != OrderStatus.cancelled,
      )
      .length;

  List<AdminOrder> get today {
    final now = DateTime.now();
    return [
      for (final o in orders)
        if (o.date.toLocal().year == now.year &&
            o.date.toLocal().month == now.month &&
            o.date.toLocal().day == now.day)
          o,
    ];
  }

  List<Product> get lowStockProducts =>
      [
        for (final p in products)
          if (p.stock <= lowStock) p,
      ]..sort((a, b) => a.stock.compareTo(b.stock));

  /// Revenue for each of the last [days] days, oldest first.
  List<({DateTime day, int total})> dailyRevenue([int days = 14]) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - (days - 1));
    final totals = List.filled(days, 0);
    for (final o in orders) {
      if (!o.countsAsSale) continue;
      final d = o.date.toLocal();
      final i = DateTime(d.year, d.month, d.day).difference(start).inDays;
      if (i >= 0 && i < days) totals[i] += o.total;
    }
    return [
      for (var i = 0; i < days; i++)
        (day: DateTime(start.year, start.month, start.day + i), total: totals[i]),
    ];
  }

  List<AdminOrder> ordersOf(String uid) =>
      [for (final o in orders) if (o.userId == uid) o];

  bool isAdmin(String uid) => admins.any((a) => a.uid == uid);

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
