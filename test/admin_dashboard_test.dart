/// MODULE: Admin dashboard tests — AdminRepository and AdminData against an
/// in-memory Firestore and mock auth: who counts as an admin, the live
/// all-orders list, status steps, cancel puts stock back, product add/edit,
/// admin add/remove, the dashboard figures and the sign-in page.
library;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:feriwala/admin/admin_app.dart';
import 'package:feriwala/admin/data/admin_data.dart';
import 'package:feriwala/admin/data/admin_repository.dart';
import 'package:feriwala/data/models/models.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;

  MockFirebaseAuth signedIn(String uid, String email) => MockFirebaseAuth(
    signedIn: true,
    mockUser: MockUser(uid: uid, email: email),
  );

  Map<String, Object?> product(int id, {int stock = 10, int sold = 0}) => {
    'id': id,
    'title': 'Product $id',
    'description': 'Test item',
    'category': 'smartphones',
    'price': 1000,
    'discount': 0,
    'rating': 4.5,
    'stock': stock,
    'sold': sold,
    'brand': 'Test',
    'thumbnail': '',
    'images': <String>[],
    'reviews': <Object>[],
  };

  Future<void> addOrder(
    String uid,
    String id, {
    String status = 'placed',
    required DateTime date,
    int total = 2000,
    List<Map<String, Object>>? lines,
  }) => db.collection('users').doc(uid).collection('orders').doc(id).set({
    'id': id,
    'userId': uid,
    'date': date.toIso8601String(),
    'status': status,
    'total': total,
    'subtotal': total,
    'delivery': 0,
    'discount': 0,
    'coupon': null,
    'payment': 'Cash on delivery',
    'address': 'House 1, Road 2, Dhaka',
    'customerName': 'Shopper $uid',
    'customerEmail': '$uid@example.com',
    'lines':
        lines ??
        [
          {
            'productId': 1,
            'title': 'Product 1',
            'thumbnail': '',
            'price': 1000,
            'qty': 2,
          },
        ],
  });

  Future<int> stock(int id) async =>
      (await db.collection('products').doc('$id').get()).data()!['stock']
          as int;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('products').doc('1').set(product(1, stock: 8, sold: 2));
    await db.collection('products').doc('2').set(product(2, stock: 3));
  });

  group('access', () {
    test('owner is always an admin, listed users are, shoppers are not', () async {
      final owner = AdminRepository(
        db: db,
        auth: signedIn('o', AdminRepository.ownerEmail),
      );
      expect(await owner.isAdmin(), isTrue);

      final shopper = AdminRepository(db: db, auth: signedIn('s', 's@x.com'));
      expect(await shopper.isAdmin(), isFalse);

      await owner.addAdmin(const Customer('s', 'Sam', 's@x.com', '', null));
      expect(await shopper.isAdmin(), isTrue);

      expect(
        await AdminRepository(db: db, auth: MockFirebaseAuth()).isAdmin(),
        isFalse,
      );
    });

    test('an admin cannot remove themselves but can remove others', () async {
      final repo = AdminRepository(db: db, auth: signedIn('a', 'a@x.com'));
      await repo.addAdmin(const Customer('a', 'A', 'a@x.com', '', null));
      await repo.addAdmin(const Customer('b', 'B', 'b@x.com', '', null));
      expect(() => repo.removeAdmin('a'), throwsStateError);
      await repo.removeAdmin('b');
      final left = await repo.admins().first;
      expect(left.map((a) => a.uid), ['a']);
    });
  });

  group('orders', () {
    late AdminRepository repo;
    setUp(() {
      repo = AdminRepository(
        db: db,
        auth: signedIn('o', AdminRepository.ownerEmail),
      );
    });

    test('lists every shopper\'s orders, newest first', () async {
      await addOrder('u1', 'FW00000001', date: DateTime(2026, 11, 20));
      await addOrder('u2', 'FW00000002', date: DateTime(2026, 11, 25));
      await addOrder('u1', 'FW00000003', date: DateTime(2026, 11, 22));
      final orders = await repo.orders().first;
      expect(orders.map((o) => o.id), [
        'FW00000002',
        'FW00000003',
        'FW00000001',
      ]);
      expect(orders.first.userId, 'u2');
      expect(orders.first.customerName, 'Shopper u2');
      expect(orders.first.status, OrderStatus.placed);
      expect(orders.first.items, 2);
    });

    test('moves an order step by step and records who did it', () async {
      await addOrder('u1', 'FW00000001', date: DateTime(2026, 11, 25));
      var o = (await repo.orders().first).single;
      expect(o.nextSteps, [OrderStatus.confirmed, OrderStatus.cancelled]);

      await repo.setStatus(o, OrderStatus.confirmed);
      o = (await repo.orders().first).single;
      expect(o.status, OrderStatus.confirmed);
      expect(o.handledBy, AdminRepository.ownerEmail);

      await repo.setStatus(o, OrderStatus.shipped);
      o = (await repo.orders().first).single;
      await repo.setStatus(o, OrderStatus.delivered);
      o = (await repo.orders().first).single;
      expect(o.status, OrderStatus.delivered);
      expect(o.nextSteps, isEmpty);
    });

    test('refuses skipped steps and stale screens', () async {
      await addOrder('u1', 'FW00000001', date: DateTime(2026, 11, 25));
      final o = (await repo.orders().first).single;
      expect(() => repo.setStatus(o, OrderStatus.delivered), throwsStateError);

      // Someone else confirms it meanwhile; this screen still says placed.
      await o.ref.update({'status': 'confirmed'});
      await expectLater(
        repo.setStatus(o, OrderStatus.confirmed),
        throwsStateError,
      );
    });

    test('cancelling puts the items back in stock', () async {
      await addOrder(
        'u1',
        'FW00000001',
        date: DateTime(2026, 11, 25),
        lines: [
          {'productId': 1, 'title': 'P1', 'thumbnail': '', 'price': 1000, 'qty': 2},
          {'productId': 2, 'title': 'P2', 'thumbnail': '', 'price': 500, 'qty': 1},
          // A product deleted since the order was placed is skipped.
          {'productId': 99, 'title': 'Gone', 'thumbnail': '', 'price': 1, 'qty': 1},
        ],
      );
      final o = (await repo.orders().first).single;
      await repo.setStatus(o, OrderStatus.cancelled, note: 'Out of area');
      expect(await stock(1), 10);
      expect(await stock(2), 4);
      final sold = (await db.collection('products').doc('1').get())
          .data()!['sold'];
      expect(sold, 0);
      final after = (await repo.orders().first).single;
      expect(after.status, OrderStatus.cancelled);
      expect(after.statusNote, 'Out of area');
    });
  });

  group('products', () {
    late AdminRepository repo;
    setUp(() {
      repo = AdminRepository(
        db: db,
        auth: signedIn('o', AdminRepository.ownerEmail),
      );
    });

    test('adds a product with the next id and edits it', () async {
      final id = await repo.saveProduct(
        title: '  New phone ',
        description: 'Fresh',
        category: 'smartphones',
        brand: 'Brand',
        price: 15000,
        discount: 10,
        stock: 5,
        thumbnail: 'https://example.com/p.png',
      );
      expect(id, 1001);
      var p = (await repo.products().first).firstWhere((p) => p.id == id);
      expect(p.title, 'New phone');
      expect(p.soldCount, 0);
      expect(p.images, ['https://example.com/p.png']);

      await repo.saveProduct(
        id: id,
        title: 'New phone',
        description: 'Fresh',
        category: 'smartphones',
        brand: 'Brand',
        price: 14000,
        discount: 10,
        stock: 0,
        thumbnail: 'https://example.com/p.png',
      );
      p = (await repo.products().first).firstWhere((p) => p.id == id);
      expect(p.price, 14000);
      expect(p.stock, 0);
      expect(p.images, ['https://example.com/p.png'], reason: 'kept');

      await repo.deleteProduct(id);
      expect((await repo.products().first).map((p) => p.id), [1, 2]);
    });

    test('rejects bad values', () {
      Future<int> save({String title = 'X', int price = 1, int discount = 0, int stock = 1}) =>
          repo.saveProduct(
            title: title,
            description: '',
            category: 'smartphones',
            brand: '',
            price: price,
            discount: discount,
            stock: stock,
            thumbnail: '',
          );
      expect(() => save(title: ' '), throwsArgumentError);
      expect(() => save(price: -1), throwsArgumentError);
      expect(() => save(discount: 100), throwsArgumentError);
      expect(() => save(stock: -1), throwsArgumentError);
    });
  });

  test('dashboard figures leave out cancelled orders', () async {
    final now = DateTime.now();
    await addOrder('u1', 'FW00000001', date: now, total: 3000);
    await addOrder('u1', 'FW00000002', date: now, total: 500, status: 'cancelled');
    await addOrder(
      'u2',
      'FW00000003',
      date: now.subtract(const Duration(days: 3)),
      total: 1200,
      status: 'delivered',
    );
    await db.collection('users').doc('u1').set({'name': 'One', 'email': 'u1@x.com'});

    final data = AdminData(
      AdminRepository(db: db, auth: signedIn('o', AdminRepository.ownerEmail)),
    );
    addTearDown(data.dispose);
    await pumpEventQueue();

    expect(data.ordersLoaded, isTrue);
    expect(data.revenue, 4200);
    expect(data.count(OrderStatus.placed), 1);
    expect(data.open, 1);
    expect(data.today.length, 2);
    expect(data.dailyRevenue().last.total, 3000);
    expect(data.lowStockProducts.map((p) => p.id), [2]);
    expect(data.customers.single.name, 'One');
    expect(data.ordersOf('u1').length, 2);
  });

  testWidgets('signed-out visitors see the sign-in page', (tester) async {
    await tester.pumpWidget(
      AdminApp(
        repository: AdminRepository(db: db, auth: MockFirebaseAuth()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('feriWala Admin'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('shoppers are turned away', (tester) async {
    await tester.pumpWidget(
      AdminApp(
        repository: AdminRepository(db: db, auth: signedIn('s', 's@x.com')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No admin access'), findsOneWidget);
  });

  testWidgets('the owner reaches the overview', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await addOrder('u1', 'FW00000001', date: DateTime.now());
    await tester.pumpWidget(
      AdminApp(
        repository: AdminRepository(
          db: db,
          auth: signedIn('o', AdminRepository.ownerEmail),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Waiting for confirmation'), findsOneWidget);
    expect(find.text('FW00000001  ·  Shopper u1'), findsOneWidget);

    // Open the order and confirm it.
    await tester.tap(find.text('FW00000001  ·  Shopper u1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm order'));
    await tester.pumpAndSettle();
    final o = await db
        .collection('users')
        .doc('u1')
        .collection('orders')
        .doc('FW00000001')
        .get();
    expect(o.data()!['status'], 'confirmed');
  });
}
