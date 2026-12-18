import 'package:flutter/material.dart';
import '../../core/route_names.dart';
import 'keranjang_page.dart';
import 'checkout_page.dart';
import 'riwayat_pesanan_page.dart';
import 'detail_pesanan_page.dart';
import 'seller_orders_page.dart';
import 'detail_pesanan_masuk_page.dart';

class PesananRoutes {
  PesananRoutes._();

  static Map<String, WidgetBuilder> get routes => {
    // Halaman pembeli
    AppRoutes.keranjang: (context) => const KeranjangPage(),

    AppRoutes.checkout: (context) => const CheckoutPage(),

    AppRoutes.pesanan: (context) => const RiwayatPesananPage(),

    AppRoutes.pesananDetail: (context) => const DetailPesananPage(),

    // Halaman penjual
    AppRoutes.kantinPesanan: (context) => const SellerOrdersPage(),

    AppRoutes.kantinPesananDetail: (context) => const DetailPesananMasukPage(),
  };
}
