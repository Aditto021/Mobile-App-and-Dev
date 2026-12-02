/// MODULE: Firebase backend tests — the app's Shop on FirebaseShopApi with
/// an in-memory Firestore and a mock Firebase Auth (no network): sign-up,
/// cart and wishlist across devices, checkout in a transaction, refusals,
/// account deletion and sign-in ids for mobile numbers.
library;

import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:feriwala/data/api/api_client.dart';
import 'package:feriwala/data/firebase/firebase_shop_api.dart';
import 'package:feriwala/data/state/shop_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const password = 'Secret#123';

/// Auth that refuses every password, like Firebase with wrong details.
class WrongPasswordAuth extends MockFirebaseAuth {
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async => throw FirebaseAuthException(code: 'invalid-credential');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore db;
  final shops = <Shop>[];

  Future<Shop> device(FirebaseAuth auth) async {
    SharedPreferences.setMockInitialValues({});
    final shop = Shop(api: FirebaseShopApi(auth: auth, db: db));
    shops.add(shop);
    await shop.load();
    await shop.refresh();
    return shop;
  }

  Future<int> stockOf(int id) async =>
      ((await db.collection('products').doc('$id').get()).data()!['stock']
              as num)
          .toInt();

  setUp(() async {
    db = FakeFirebaseFirestore();
    final products = jsonDecode(
      File('assets/data/products.json').readAsStringSync(),
    ) as List;
    final batch = db.batch();
    for (final p in products.cast<Map<String, dynamic>>()) {
      batch.set(db.collection('products').doc('${p['id']}'), {
        ...p,
        'sold': p['sold'] is int ? p['sold'] : 0,
      });
    }
    await batch.commit();
  });

  tearDown(() {
    for (final s in shops) {
      s.dispose();
    }
    shops.clear();
  });

  test('the catalogue comes from Firestore', () async {
    final shop = await device(MockFirebaseAuth());
    expect(shop.online, isTrue);
    expect(shop.products.length, greaterThanOrEqualTo(200));
  });

  test('account, cart and wishlist follow the shopper to a new device, '
      'and checkout lowers the stock', () async {
    final phoneAuth = MockFirebaseAuth();
    final phone = await device(phoneAuth);
    expect(
      await phone.register('Rahim Uddin', 'rahim@example.com', password),
      AuthResult.online,
    );
    final uid = phoneAuth.currentUser!.uid;
    final p = phone.products.firstWhere((p) => p.stock >= 2);
    phone
      ..addToCart(p, 2)
      ..toggleWish(p);
    expect(phone.applyCoupon(' feriwala10 '), isTrue);
    await phone.flush();

    final saved = (await db.collection('users').doc(uid).get()).data()!;
    expect(saved['name'], 'Rahim Uddin');
    expect((saved['cart'] as Map)['items'], {'${p.id}': 2});
    expect(saved['wishlist'], [p.id]);

    // Same account on a tablet.
    final tablet = await device(
      MockFirebaseAuth(
        mockUser: MockUser(uid: uid, email: 'rahim@example.com'),
      ),
    );
    expect(
      await tablet.login('rahim@example.com', password, offlineName: 'x'),
      AuthResult.online,
    );
    expect(tablet.userName, 'Rahim Uddin');
    expect(tablet.qtyOf(p.id), 2);
    expect(tablet.couponCode, 'FERIWALA10');
    expect(tablet.isWished(p.id), isTrue);

    final before = await stockOf(p.id);
    final expected = tablet.total;
    final order = await tablet.checkout('bKash');
    expect(order.id, matches(RegExp(r'^FW\d{8}$')));
    expect(order.total, expected);
    expect(tablet.cart, isEmpty);
    expect(await stockOf(p.id), before - 2);

    final stored = await db
        .collection('users')
        .doc(uid)
        .collection('orders')
        .doc(order.id)
        .get();
    expect(stored.data()!['total'], expected);
    expect(stored.data()!['payment'], 'bKash');

    await phone.refresh();
    expect(phone.orders.map((o) => o.id), contains(order.id));
  });

  test('a sold-out item is refused and nothing changes', () async {
    final shop = await device(MockFirebaseAuth());
    await shop.register('Rahim Uddin', 'rahim@example.com', password);
    final p = shop.products.firstWhere((p) => p.stock > 0 && p.stock < 98);
    shop.addToCart(p, p.stock + 1);
    await expectLater(
      shop.checkout('Cash on delivery'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'out_of_stock'),
      ),
    );
    expect(await stockOf(p.id), p.stock);
    expect(shop.qtyOf(p.id), p.stock + 1);
    expect(shop.orders, isEmpty);
  });

  test('guests must sign in to order, and phone-only orders from an older '
      'version are not shown as real orders', () async {
    // An order an older version kept on this device only.
    SharedPreferences.setMockInitialValues({});
    final old = Shop();
    shops.add(old);
    await old.load();
    old.addToCart(old.products.firstWhere((p) => p.stock > 0));
    final ghost = old.placeOrder('Cash on delivery');

    final shop = Shop(api: FirebaseShopApi(auth: MockFirebaseAuth(), db: db));
    shops.add(shop);
    await shop.load();
    shop.addToCart(shop.products.firstWhere((p) => p.stock > 0));
    await expectLater(
      shop.checkout('Cash on delivery'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'sign_in_required'),
      ),
    );
    expect(shop.cart, isNotEmpty);

    await shop.register('Rahim Uddin', 'rahim@example.com', password);
    expect(shop.orders.map((o) => o.id), isNot(contains(ghost.id)));
    final order = await shop.checkout('Cash on delivery');
    expect(shop.orders.map((o) => o.id), [order.id]);
  });

  test('a wrong password shows a clear message', () async {
    final shop = await device(WrongPasswordAuth());
    await expectLater(
      shop.login('rahim@example.com', 'Wrong#123', offlineName: 'x'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', contains('Wrong'))
            .having((e) => e.status, 'status', 401),
      ),
    );
    expect(shop.hasAccount, isFalse);
  });

  test('an unknown payment method is refused', () async {
    final auth = MockFirebaseAuth();
    final api = FirebaseShopApi(auth: auth, db: db);
    await api.register('Rahim Uddin', 'rahim@example.com', password);
    await expectLater(
      api.placeOrder(
        items: {1001: 1},
        coupon: null,
        payment: 'Gold coins',
        address: 'House 12, Road 5, Dhanmondi, Dhaka',
      ),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 400)),
    );
  });

  test('deleting the account removes its data from Firestore', () async {
    final auth = MockFirebaseAuth();
    final shop = await device(auth);
    await shop.register('Rahim Uddin', 'rahim@example.com', password);
    final uid = auth.currentUser!.uid;
    shop.addToCart(shop.products.firstWhere((p) => p.stock > 0));
    await shop.checkout('bKash');
    await shop.deleteAccount(password: password);
    expect(shop.hasAccount, isFalse);
    expect(shop.orders, isEmpty);
    expect((await db.collection('users').doc(uid).get()).exists, isFalse);
    expect(
      (await db.collection('users').doc(uid).collection('orders').get()).docs,
      isEmpty,
    );
  });

  test('mobile numbers sign in with a stand-in address', () {
    expect(
      FirebaseShopApi.authEmailFor('+880 1712-345678'),
      '01712345678@phone.feriwala.app',
    );
    expect(
      FirebaseShopApi.authEmailFor('01712345678'),
      '01712345678@phone.feriwala.app',
    );
    expect(
      FirebaseShopApi.authEmailFor(' Rahim@Example.com '),
      'rahim@example.com',
    );
  });
}
