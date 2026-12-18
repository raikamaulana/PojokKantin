import 'cart_model.dart';

/// An order draft always belongs to exactly one kantin.
class OrderDraft {
  OrderDraft._(this.buyerId, CartGroup group)
    : kantinId = group.kantinId,
      lines = List.unmodifiable(group.lines),
      estimatedTotal = group.total;

  factory OrderDraft.fromReview(CartReview review, String kantinId) {
    final group = review.groupFor(kantinId);
    if (group == null || !group.canCheckout) {
      throw const CartException(
        'Periksa ketersediaan dan harga kantin ini sebelum checkout.',
      );
    }
    return OrderDraft._(review.owner, group);
  }

  final String buyerId, kantinId;
  final List<CartLine> lines;
  final int estimatedTotal;
}
