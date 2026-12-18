import '../models/cart_model.dart';
import '../models/order_draft.dart';
import 'cart_service.dart';

class OrderService {
  OrderService._();

  // Review only the selected kantin; no order is created at this phase.
  static Future<OrderDraft> prepareCheckout(
    String owner,
    String kantinId,
  ) async {
    if (kantinId.trim().isEmpty) {
      throw const CartException('Pilih kantin yang ingin di-checkout.');
    }
    final review = await CartService.review(owner, kantinId: kantinId);
    return OrderDraft.fromReview(review, kantinId);
  }
}
