/// MODULE: Order model — a placed order, its lines and its delivery
/// status: set by the shop (admin dashboard) for account orders, simulated
/// for orders kept only on the phone. Saved to the device as JSON.
library;

enum OrderStatus {
  placed('Placed'),
  confirmed('Confirmed'),
  shipped('Shipped'),
  delivered('Delivered'),
  cancelled('Cancelled');

  const OrderStatus(this.label);
  final String label;

  /// The steps an order moves through, in order (cancelled is not one).
  static const flow = [placed, confirmed, shipped, delivered];

  static OrderStatus? parse(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

class Order {
  final String id;
  final DateTime date;
  final List<
    ({int productId, String title, String thumbnail, int price, int qty})
  >
  lines;
  final int total;
  final String payment;
  final String address;

  /// Status set by the shop; null for orders that only live on the phone.
  final String? tracked;
  const Order({
    required this.id,
    required this.date,
    required this.lines,
    required this.total,
    required this.payment,
    required this.address,
    this.tracked,
  });

  bool get isTracked => OrderStatus.parse(tracked) != null;

  /// The shop's status when there is one; otherwise orders advance one
  /// step per elapsed minute (simulated tracking for offline orders).
  OrderStatus get status {
    final t = OrderStatus.parse(tracked);
    if (t != null) return t;
    final mins = DateTime.now().difference(date).inMinutes;
    return OrderStatus.flow[mins.clamp(0, OrderStatus.flow.length - 1)];
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'total': total,
    'payment': payment,
    'address': address,
    'status': ?tracked,
    'lines': [
      for (final l in lines)
        {
          'productId': l.productId,
          'title': l.title,
          'thumbnail': l.thumbnail,
          'price': l.price,
          'qty': l.qty,
        },
    ],
  };

  factory Order.fromJson(Map<String, dynamic> j) => Order(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    total: j['total'] as int,
    payment: j['payment'] as String,
    address: j['address'] as String,
    tracked: j['status'] as String?,
    lines: [
      for (final l in (j['lines'] as List).cast<Map<String, dynamic>>())
        (
          productId: l['productId'] as int,
          title: l['title'] as String,
          thumbnail: l['thumbnail'] as String,
          price: l['price'] as int,
          qty: l['qty'] as int,
        ),
    ],
  );
}
