/// MODULE: Shop backend contract — everything the app asks of its backend,
/// so the app state (Shop) works the same with Firebase or the REST server.
///
/// Contains: ApiUser, ApiSession, RemoteCart, ShopBackend.
library;

import '../models/models.dart';

typedef ApiUser = ({String name, String email, String address});

/// A signed-in session. [token] identifies it on this device (the REST
/// server's bearer token, or the Firebase user id).
typedef ApiSession = ({String token, ApiUser user});
typedef RemoteCart = ({Map<int, int> items, String? coupon});

/// Every failure is reported as an `ApiException` (see api_client.dart):
/// `offline: true` when the backend can't be reached, `status: 401` when
/// the session is over.
abstract interface class ShopBackend {
  /// The current session token; null after sign-out.
  set token(String? t);

  // ---- Catalogue ----
  Future<List<Product>> products();

  // ---- Account ----
  Future<ApiSession> register(String name, String email, String password);
  Future<ApiSession> login(String email, String password);

  /// Ends [token]'s session.
  Future<void> logout(String token);
  Future<ApiUser> me();
  Future<ApiUser> updateMe({String? name, String? address});

  /// Deletes the signed-in account and all its data. Some backends ask for
  /// the [password] again before deleting.
  Future<void> deleteAccount({String? password});

  // ---- Cart & wishlist ----
  Future<RemoteCart> cart();

  /// Replaces the saved cart with [items] (productId → qty) and [coupon].
  Future<RemoteCart> putCart(Map<int, int> items, String? coupon);
  Future<List<int>> wishlist();
  Future<List<int>> putWishlist(Iterable<int> ids);

  // ---- Orders ----
  Future<List<Order>> orders();

  /// Places an order for exactly these lines; the backend checks stock and
  /// works out the total.
  Future<Order> placeOrder({
    required Map<int, int> items,
    required String? coupon,
    required String payment,
    required String address,
  });
}
