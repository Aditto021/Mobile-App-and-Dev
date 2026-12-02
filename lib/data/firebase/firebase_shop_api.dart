/// MODULE: Firebase backend — the ShopBackend on Google Firebase:
/// Firebase Authentication for accounts and Cloud Firestore for the
/// catalogue, profiles, carts, wishlists and orders.
///
/// Firestore layout (rules in firestore.rules):
///   products/{id}                 one document per product, with live stock
///   users/{uid}                   name, login id, address, cart, wishlist
///   users/{uid}/orders/{orderId}  the shopper's orders (FW + 8 digits)
///
/// Contains: FirebaseShopApi.
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/config/brand_config.dart';
import '../api/api_client.dart';
import '../api/shop_backend.dart';
import '../models/models.dart';

class FirebaseShopApi implements ShopBackend {
  final FirebaseAuth auth;
  final FirebaseFirestore db;

  /// How long a write may wait for the server. Firestore keeps the write
  /// queued after that and sends it when the phone is back online.
  final Duration writeTimeout;

  /// How long checkout may take. Longer than other writes: the first
  /// request after the app opens can take several seconds to connect, and
  /// giving up early would refuse a good order.
  final Duration checkoutTimeout;

  /// How long to wait for Firebase to load a saved sign-in at start-up.
  final Duration sessionRestoreTimeout;

  FirebaseShopApi({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    this.writeTimeout = const Duration(seconds: 8),
    this.checkoutTimeout = const Duration(seconds: 30),
    this.sessionRestoreTimeout = const Duration(seconds: 20),
  }) : auth = auth ?? FirebaseAuth.instance,
       db = db ?? FirebaseFirestore.instance;

  /// Payment methods the checkout offers (same list as the REST server).
  static const payments = [
    'bKash',
    'Nagad',
    'Credit / Debit card',
    'Cash on delivery',
  ];

  /// Mobile numbers sign in through Firebase's email/password provider
  /// with this stand-in address, e.g. 01712345678@phone.feriwala.app.
  static const phoneDomain = 'phone.feriwala.app';

  static const _maxQty = 99;

  CollectionReference<Map<String, dynamic>> get _products =>
      db.collection('products');
  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _orders(String uid) =>
      _userDoc(uid).collection('orders');

  // ------------------------------------------------------------- helpers

  /// Firebase's sign-in address for what the shopper typed: an email as
  /// it is (lower case), or a Bangladeshi mobile number as 01XXXXXXXXX
  /// at [phoneDomain].
  static String authEmailFor(String login) {
    final s = login.trim().toLowerCase();
    if (s.contains('@')) return s;
    var digits = s.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('880')) digits = digits.substring(2);
    return '$digits@$phoneDomain';
  }

  /// The signed-in user's id. Waits for Firebase to restore a saved session
  /// after the app starts (slow phones and browsers can take several
  /// seconds). Firebase reports "no user" as soon as it knows; running out
  /// of time only means it is still loading, so that counts as offline and
  /// the shopper stays signed in.
  Future<String> _uid() async {
    var user = auth.currentUser;
    user ??= await auth.authStateChanges().first.timeout(sessionRestoreTimeout);
    if (user == null) {
      throw const ApiException('Please sign in again.', status: 401);
    }
    return user.uid;
  }

  /// Runs [body] and turns every Firebase error into an [ApiException]
  /// the app already knows how to show.
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on ApiException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    } on FirebaseException catch (e) {
      throw _dataError(e);
    } on TimeoutException {
      throw const ApiException(
        'No connection. Your changes are saved on this phone.',
        offline: true,
      );
    }
  }

  ApiException _authError(FirebaseAuthException e) => switch (e.code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' ||
    'invalid-email' ||
    'INVALID_LOGIN_CREDENTIALS' => const ApiException(
      'Wrong email/phone or password.',
      status: 401,
      code: 'wrong_credentials',
    ),
    'email-already-in-use' => const ApiException(
      'An account with this email or phone already exists. Sign in instead.',
      status: 409,
      code: 'account_exists',
    ),
    'weak-password' => const ApiException(
      'Choose a stronger password.',
      status: 400,
    ),
    'too-many-requests' => const ApiException(
      'Too many attempts. Wait a minute and try again.',
      status: 429,
    ),
    'requires-recent-login' => const ApiException(
      'For your safety, enter your password to delete the account.',
      status: 403,
      code: 'requires_recent_login',
    ),
    'user-disabled' => const ApiException(
      'This account has been disabled.',
      status: 403,
    ),
    'network-request-failed' => const ApiException(
      'No connection. Try again when you are online.',
      offline: true,
    ),
    'operation-not-allowed' => const ApiException(
      'Email sign-in is turned off in Firebase.',
      status: 503,
    ),
    _ => ApiException(e.message ?? 'Sign-in failed (${e.code}).', status: 400),
  };

  ApiException _dataError(FirebaseException e) => switch (e.code) {
    'unavailable' || 'deadline-exceeded' => const ApiException(
      'No connection. Your changes are saved on this phone.',
      offline: true,
    ),
    'unauthenticated' => const ApiException(
      'Please sign in again.',
      status: 401,
    ),
    'permission-denied' => ApiException(
      auth.currentUser == null
          ? 'Please sign in again.'
          : 'That is not allowed.',
      status: auth.currentUser == null ? 401 : 403,
    ),
    'not-found' => const ApiException('Not found.', status: 404),
    _ => ApiException(e.message ?? 'Something went wrong (${e.code}).'),
  };

  /// Firestore can hand back a whole number as a double (on the web); the
  /// app's models expect ints for counts and prices.
  static dynamic _clean(dynamic v) => switch (v) {
    double d when d == d.roundToDouble() && d.isFinite => d.toInt(),
    Map m => {for (final e in m.entries) e.key as String: _clean(e.value)},
    List l => [for (final x in l) _clean(x)],
    Timestamp t => t.toDate().toIso8601String(),
    _ => v,
  };

  static Map<String, dynamic> _json(Map<String, dynamic>? data) =>
      (_clean(data ?? const {}) as Map).cast<String, dynamic>();

  static ApiUser _user(Map<String, dynamic> j) => (
    name: j['name'] as String? ?? '',
    email: j['email'] as String? ?? '',
    address: j['address'] as String? ?? '',
  );

  Future<void> _write(Future<void> w) => w.timeout(writeTimeout);

  // ------------------------------------------------------------ catalogue

  @override
  Future<List<Product>> products() => _guard(() async {
    final snap = await _products.get();
    final list = [
      for (final d in snap.docs)
        Product.fromJson({..._json(d.data()), 'id': int.parse(d.id)}),
    ]..sort((a, b) => a.id.compareTo(b.id));
    return list;
  });

  // -------------------------------------------------------------- account

  @override
  Future<ApiSession> register(String name, String email, String password) =>
      _guard(() async {
        final cred = await auth.createUserWithEmailAndPassword(
          email: authEmailFor(email),
          password: password,
        );
        final uid = cred.user!.uid;
        final profile = {
          'name': name.trim(),
          'email': email.trim(),
          'address': '',
          'cart': {'items': <String, int>{}, 'coupon': null},
          'wishlist': <int>[],
          'createdAt': FieldValue.serverTimestamp(),
        };
        await _write(_userDoc(uid).set(profile));
        return (
          token: uid,
          user: (name: name.trim(), email: email.trim(), address: ''),
        );
      });

  @override
  Future<ApiSession> login(String email, String password) => _guard(() async {
    final cred = await auth.signInWithEmailAndPassword(
      email: authEmailFor(email),
      password: password,
    );
    final uid = cred.user!.uid;
    final doc = await _userDoc(uid).get();
    if (!doc.exists) {
      // Signed up before the profile was saved: start a fresh profile.
      await _write(
        _userDoc(uid).set({
          'name': cred.user!.displayName ?? email.split('@').first,
          'email': email.trim(),
          'address': '',
          'cart': {'items': <String, int>{}, 'coupon': null},
          'wishlist': <int>[],
          'createdAt': FieldValue.serverTimestamp(),
        }),
      );
    }
    return (token: uid, user: await me());
  });

  @override
  set token(String? t) {
    // Firebase keeps its own session; a cleared token means signed out.
    if (t == null && auth.currentUser != null) {
      unawaited(auth.signOut().then((_) {}, onError: (Object _) {}));
    }
  }

  @override
  Future<void> logout(String token) => _guard(() => auth.signOut());

  @override
  Future<ApiUser> me() => _guard(() async {
    final doc = await _userDoc(await _uid()).get();
    if (!doc.exists) throw const ApiException('Account not found.', status: 401);
    return _user(_json(doc.data()));
  });

  @override
  Future<ApiUser> updateMe({String? name, String? address}) =>
      _guard(() async {
        final uid = await _uid();
        if (address != null) {
          final a = address.trim();
          if (a.length < 10 || a.length > 200) {
            throw const ApiException(
              'Enter the full delivery address (10 to 200 characters).',
              status: 400,
            );
          }
        }
        if (name != null && name.trim().length < 2) {
          throw const ApiException('Enter your name.', status: 400);
        }
        await _write(
          _userDoc(uid).set({
            'name': ?name?.trim(),
            'address': ?address?.trim(),
          }, SetOptions(merge: true)),
        );
        return me();
      });

  @override
  Future<void> deleteAccount({String? password}) => _guard(() async {
    final user = auth.currentUser;
    if (user == null) {
      throw const ApiException('Please sign in again.', status: 401);
    }
    // Firebase only deletes an account after a recent sign-in, so confirm
    // the password first when the shopper gave it.
    if (password != null && password.isNotEmpty && user.email != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    }
    final uid = user.uid;
    final orders = await _orders(uid).get();
    final batch = db.batch();
    for (final o in orders.docs) {
      batch.delete(o.reference);
    }
    batch.delete(_userDoc(uid));
    await _write(batch.commit());
    await user.delete();
  });

  // ---------------------------------------------------- cart and wishlist

  static RemoteCart _cart(Map<String, dynamic> j) {
    final cart = (j['cart'] as Map?)?.cast<String, dynamic>() ?? const {};
    final items = (cart['items'] as Map?)?.cast<String, dynamic>() ?? const {};
    return (
      items: {
        for (final e in items.entries)
          if (int.tryParse(e.key) != null && e.value is num)
            int.parse(e.key): (e.value as num).toInt(),
      },
      coupon: cart['coupon'] as String?,
    );
  }

  @override
  Future<RemoteCart> cart() => _guard(() async {
    final doc = await _userDoc(await _uid()).get();
    return _cart(_json(doc.data()));
  });

  @override
  Future<RemoteCart> putCart(Map<int, int> items, String? coupon) =>
      _guard(() async {
        final uid = await _uid();
        final clean = {
          for (final e in items.entries)
            if (e.value > 0) '${e.key}': e.value.clamp(1, _maxQty),
        };
        final code = Brand.couponCode == coupon?.trim().toUpperCase()
            ? Brand.couponCode
            : null;
        await _write(
          _userDoc(uid).set({
            'cart': {'items': clean, 'coupon': code},
          }, SetOptions(merge: true)),
        );
        return (
          items: {for (final e in clean.entries) int.parse(e.key): e.value},
          coupon: code,
        );
      });

  @override
  Future<List<int>> wishlist() => _guard(() async {
    final doc = await _userDoc(await _uid()).get();
    final ids = _json(doc.data())['wishlist'] as List? ?? const [];
    return [for (final id in ids) if (id is int) id];
  });

  @override
  Future<List<int>> putWishlist(Iterable<int> ids) => _guard(() async {
    final uid = await _uid();
    final list = ids.toSet().toList();
    await _write(
      _userDoc(uid).set({'wishlist': list}, SetOptions(merge: true)),
    );
    return list;
  });

  // --------------------------------------------------------------- orders

  @override
  Future<List<Order>> orders() => _guard(() async {
    final snap = await _orders(await _uid()).get();
    return [for (final d in snap.docs) Order.fromJson(_json(d.data()))]
      ..sort((a, b) => b.date.compareTo(a.date));
  });

  /// One transaction: checks every product's stock, prices the order with
  /// the shop rules, saves it, lowers the stock and empties the cart. If
  /// anything is sold out, nothing changes.
  @override
  Future<Order> placeOrder({
    required Map<int, int> items,
    required String? coupon,
    required String payment,
    required String address,
  }) => _guard(() async {
    final uid = await _uid();
    if (!payments.contains(payment)) {
      throw ApiException(
        'Choose a payment method: ${payments.join(', ')}.',
        status: 400,
      );
    }
    final addr = address.trim();
    if (addr.length < 10 || addr.length > 200) {
      throw const ApiException(
        'Enter the full delivery address (10 to 200 characters).',
        status: 400,
      );
    }
    final wanted = {
      for (final e in items.entries)
        if (e.value > 0) e.key: e.value.clamp(1, _maxQty),
    };
    if (wanted.isEmpty) {
      throw const ApiException('Your cart is empty.', status: 400);
    }

    final now = DateTime.now();
    final id =
        '${Brand.orderPrefix}${(now.millisecondsSinceEpoch % 100000000).toString().padLeft(8, '0')}';
    final orderRef = _orders(uid).doc(id);
    // Name and login id on the order, so the admin dashboard can show who
    // ordered without reading every profile.
    final profile0 = _json(
      (await _userDoc(uid).get().timeout(checkoutTimeout)).data(),
    );
    final customerName = profile0['name'] as String? ?? '';
    final customerEmail = profile0['email'] as String? ?? '';

    final order = await db.runTransaction<Map<String, dynamic>>((tx) async {
      final lines = <Map<String, dynamic>>[];
      final stockLeft = <DocumentReference<Map<String, dynamic>>, int>{};
      var subtotal = 0, savings = 0, count = 0;
      for (final e in wanted.entries) {
        final ref = _products.doc('${e.key}');
        final snap = await tx.get(ref);
        if (!snap.exists) {
          throw const ApiException(
            'A product in your cart is no longer sold.',
            status: 404,
          );
        }
        final p = Product.fromJson({..._json(snap.data()), 'id': e.key});
        if (e.value > p.stock) {
          throw ApiException(
            p.stock == 0
                ? '"${p.title}" is sold out. Remove it to continue.'
                : 'Only ${p.stock} left of "${p.title}". Lower the quantity to continue.',
            status: 409,
            code: 'out_of_stock',
          );
        }
        stockLeft[ref] = p.stock - e.value;
        count += e.value;
        subtotal += p.price * e.value;
        savings += (p.originalPrice - p.price) * e.value;
        lines.add({
          'productId': p.id,
          'title': p.title,
          'thumbnail': p.thumbnail,
          'price': p.price,
          'qty': e.value,
        });
      }
      final delivery = count == 0 || subtotal >= Brand.freeDeliveryOver
          ? 0
          : Brand.deliveryFee;
      final validCoupon = coupon?.trim().toUpperCase() == Brand.couponCode;
      final discount = validCoupon
          ? (subtotal * Brand.couponPercent / 100).round().clamp(
              0,
              Brand.couponMaxDiscount,
            )
          : 0;
      final data = <String, dynamic>{
        'id': id,
        'userId': uid,
        'date': now.toIso8601String(),
        'lines': lines,
        'subtotal': subtotal,
        'delivery': delivery,
        'discount': discount,
        'savings': savings,
        'total': subtotal + delivery - discount,
        'coupon': validCoupon ? Brand.couponCode : null,
        'payment': payment,
        'address': addr,
        'status': 'placed',
        'customerName': customerName,
        'customerEmail': customerEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      tx.set(orderRef, data);
      stockLeft.forEach((ref, left) {
        final sold = wanted[int.parse(ref.id)]!;
        tx.update(ref, {
          'stock': left,
          'sold': FieldValue.increment(sold),
        });
      });
      tx.set(_userDoc(uid), {
        'cart': {'items': <String, int>{}, 'coupon': null},
      }, SetOptions(merge: true));
      return data;
    }, timeout: checkoutTimeout);

    // Remember the address for next time (the order is already placed, so
    // this never holds up the confirmation).
    if ((profile0['address'] as String? ?? '').isEmpty) {
      unawaited(
        _userDoc(uid)
            .set({'address': addr}, SetOptions(merge: true))
            .then((_) {}, onError: (Object _) {}),
      );
    }
    return Order.fromJson({...order, 'createdAt': null, 'updatedAt': null});
  });
}
