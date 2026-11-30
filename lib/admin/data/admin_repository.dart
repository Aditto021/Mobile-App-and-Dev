/// MODULE: Admin repository — everything the admin dashboard reads from and
/// writes to Cloud Firestore: all orders (one collection-group query), order
/// status changes (a cancel puts the stock back), products, customers and
/// admin accounts. Access is enforced by firestore.rules (isAdmin()).
///
/// Contains: AdminOrder, Customer, AdminUser, AdminRepository.
library;

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/models/models.dart';

/// An order as the dashboard sees it: the order plus who placed it and
/// where it is stored.
class AdminOrder {
  final Order order;
  final String userId;
  final String customerName;
  final String customerEmail;
  final int subtotal;
  final int delivery;
  final int discount;
  final String? coupon;
  final DateTime? updatedAt;
  final String? handledBy;
  final String? statusNote;
  final DocumentReference<Map<String, dynamic>> ref;

  const AdminOrder({
    required this.order,
    required this.userId,
    required this.customerName,
    required this.customerEmail,
    required this.subtotal,
    required this.delivery,
    required this.discount,
    required this.coupon,
    required this.updatedAt,
    this.handledBy,
    this.statusNote,
    required this.ref,
  });

  OrderStatus get status => order.status;
  String get id => order.id;
  int get total => order.total;
  DateTime get date => order.date;
  int get items => order.lines.fold(0, (n, l) => n + l.qty);

  /// The steps an admin may move this order to next.
  List<OrderStatus> get nextSteps => switch (status) {
    OrderStatus.placed => [OrderStatus.confirmed, OrderStatus.cancelled],
    OrderStatus.confirmed => [OrderStatus.shipped, OrderStatus.cancelled],
    OrderStatus.shipped => [OrderStatus.delivered, OrderStatus.cancelled],
    OrderStatus.delivered || OrderStatus.cancelled => const [],
  };

  /// Revenue counts every order that was not cancelled.
  bool get countsAsSale => status != OrderStatus.cancelled;
}

class Customer {
  final String uid;
  final String name;
  final String email;
  final String address;
  final DateTime? joined;
  const Customer(this.uid, this.name, this.email, this.address, this.joined);
}

class AdminUser {
  final String uid;
  final String name;
  final String email;
  const AdminUser(this.uid, this.name, this.email);
}

class AdminRepository {
  final FirebaseFirestore db;
  final FirebaseAuth auth;

  AdminRepository({FirebaseFirestore? db, FirebaseAuth? auth})
    : db = db ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;

  /// The account that runs the shop; always an admin (see firestore.rules).
  static const ownerEmail = 'catalogue-admin@feriwala.app';

  /// Most orders the dashboard loads at once (newest first).
  static const orderLimit = 500;

  CollectionReference<Map<String, dynamic>> get _products =>
      db.collection('products');
  CollectionReference<Map<String, dynamic>> get _admins =>
      db.collection('admins');

  // ------------------------------------------------------------ helpers

  /// Firestore can return whole numbers as doubles on the web.
  static dynamic _clean(dynamic v) => switch (v) {
    double d when d.isFinite && d == d.roundToDouble() => d.toInt(),
    Map m => {for (final e in m.entries) e.key as String: _clean(e.value)},
    List l => [for (final x in l) _clean(x)],
    Timestamp t => t.toDate().toIso8601String(),
    _ => v,
  };

  static Map<String, dynamic> _json(Map<String, dynamic>? d) =>
      (_clean(d ?? const {}) as Map).cast<String, dynamic>();

  static int _int(Object? v) => v is num ? v.toInt() : 0;

  static DateTime? _date(Object? v) => switch (v) {
    Timestamp t => t.toDate(),
    String s => DateTime.tryParse(s),
    _ => null,
  };

  // ------------------------------------------------------------- access

  /// True when the signed-in user may use the dashboard.
  Future<bool> isAdmin() async {
    final user = auth.currentUser;
    if (user == null) return false;
    if (user.email == ownerEmail) return true;
    try {
      return (await _admins.doc(user.uid).get()).exists;
    } on FirebaseException {
      return false;
    }
  }

  // ------------------------------------------------------------- orders

  static AdminOrder orderFrom(DocumentSnapshot<Map<String, dynamic>> d) {
    final raw = d.data() ?? const <String, dynamic>{};
    final j = _json(raw);
    return AdminOrder(
      order: Order.fromJson(j),
      userId: j['userId'] as String? ?? d.reference.parent.parent?.id ?? '',
      customerName: j['customerName'] as String? ?? '',
      customerEmail: j['customerEmail'] as String? ?? '',
      subtotal: _int(j['subtotal']),
      delivery: _int(j['delivery']),
      discount: _int(j['discount']),
      coupon: j['coupon'] as String?,
      updatedAt: _date(raw['updatedAt']),
      handledBy: j['handledBy'] as String?,
      statusNote: j['statusNote'] as String?,
      ref: d.reference,
    );
  }

  /// Every shopper's orders, newest first, kept up to date live.
  Stream<List<AdminOrder>> orders() => db
      .collectionGroup('orders')
      .orderBy('date', descending: true)
      .limit(orderLimit)
      .snapshots()
      .map((s) => [for (final d in s.docs) orderFrom(d)]);

  /// Moves [o] to [status]. Cancelling puts the items back in stock, in the
  /// same transaction, so stock is never lost or counted twice.
  Future<void> setStatus(AdminOrder o, OrderStatus status, {String? note}) {
    if (!o.nextSteps.contains(status)) {
      throw StateError(
        'An order that is ${o.status.label.toLowerCase()} cannot become '
        '${status.label.toLowerCase()}.',
      );
    }
    final by = auth.currentUser?.email ?? auth.currentUser?.uid ?? 'admin';
    return db.runTransaction((tx) async {
      final fresh = await tx.get(o.ref);
      final current = OrderStatus.parse(fresh.data()?['status'] as String?);
      if (current != o.status) {
        throw StateError('This order changed meanwhile. Check it again.');
      }
      if (status == OrderStatus.cancelled) {
        // Read every product first (transactions read before they write).
        final products = <DocumentReference<Map<String, dynamic>>, int>{};
        for (final l in o.order.lines) {
          final ref = _products.doc('${l.productId}');
          if ((await tx.get(ref)).exists) {
            products[ref] = (products[ref] ?? 0) + l.qty;
          }
        }
        products.forEach((ref, qty) {
          tx.update(ref, {
            'stock': FieldValue.increment(qty),
            'sold': FieldValue.increment(-qty),
          });
        });
      }
      tx.update(o.ref, {
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
        'statusNote': ?note,
        'handledBy': by,
      });
    });
  }

  // ----------------------------------------------------------- products

  Stream<List<Product>> products() => _products.snapshots().map(
    (s) => [
      for (final d in s.docs)
        Product.fromJson({..._json(d.data()), 'id': int.parse(d.id)}),
    ]..sort((a, b) => a.id.compareTo(b.id)),
  );

  /// Creates or updates a product. Fields not given keep their value.
  Future<int> saveProduct({
    int? id,
    required String title,
    required String description,
    required String category,
    required String brand,
    required int price,
    required int discount,
    required int stock,
    required String thumbnail,
  }) async {
    if (title.trim().isEmpty) throw ArgumentError('Enter a product name.');
    if (price < 0) throw ArgumentError('The price cannot be negative.');
    if (discount < 0 || discount >= 100) {
      throw ArgumentError('The discount must be 0 to 99 %.');
    }
    if (stock < 0) throw ArgumentError('Stock cannot be negative.');
    final fields = {
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'brand': brand.trim(),
      'price': price,
      'discount': discount,
      'stock': stock,
      'thumbnail': thumbnail.trim(),
    };
    if (id != null) {
      await _products.doc('$id').update(fields);
      return id;
    }
    // New product: the next free id after the highest one.
    final top = await _products.get();
    var next = 1001;
    for (final d in top.docs) {
      final n = int.tryParse(d.id) ?? 0;
      if (n >= next) next = n + 1;
    }
    await _products.doc('$next').set({
      'id': next,
      ...fields,
      'images': [if (thumbnail.trim().isNotEmpty) thumbnail.trim()],
      'reviews': <Object>[],
      'rating': 0,
      'reviewCount': 0,
      'sold': 0,
      'seller': 'feriWala',
      'location': 'Dhaka',
    });
    return next;
  }

  Future<void> deleteProduct(int id) => _products.doc('$id').delete();

  // ---------------------------------------------------------- customers

  Stream<List<Customer>> customers() => db
      .collection('users')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs)
            Customer(
              d.id,
              d.data()['name'] as String? ?? '',
              d.data()['email'] as String? ?? '',
              d.data()['address'] as String? ?? '',
              _date(d.data()['createdAt']),
            ),
        ]..sort((a, b) => (b.joined ?? DateTime(2000))
            .compareTo(a.joined ?? DateTime(2000))),
      );

  // ------------------------------------------------------------- admins

  Stream<List<AdminUser>> admins() => _admins.snapshots().map(
    (s) => [
      for (final d in s.docs)
        AdminUser(
          d.id,
          d.data()['name'] as String? ?? '',
          d.data()['email'] as String? ?? '',
        ),
    ],
  );

  Future<void> addAdmin(Customer c) => _admins.doc(c.uid).set({
    'name': c.name,
    'email': c.email,
    'addedBy': auth.currentUser?.email ?? auth.currentUser?.uid ?? '',
    'addedAt': FieldValue.serverTimestamp(),
  });

  Future<void> removeAdmin(String uid) {
    if (uid == auth.currentUser?.uid) {
      throw StateError('You cannot remove your own admin access.');
    }
    return _admins.doc(uid).delete();
  }
}
