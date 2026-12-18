import 'dart:async';

import 'package:flutter/material.dart';

import '../core/models/cart_model.dart';
import '../core/services/auth_service.dart';
import '../core/services/cart_service.dart';

/// Observes the stored cart without querying the live catalogue.
/// A snapshot is never displayed for a different signed-in account.
class CartSnapshotBuilder extends StatefulWidget {
  const CartSnapshotBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, CartData? cart) builder;

  @override
  State<CartSnapshotBuilder> createState() => _CartSnapshotBuilderState();
}

class _CartSnapshotBuilderState extends State<CartSnapshotBuilder>
    with WidgetsBindingObserver {
  CartData? _cart;
  String? _owner;
  int _request = 0;
  StreamSubscription<dynamic>? _auth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CartService.revision.addListener(_onChanged);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && _owner != AuthService.currentUser?.id) {
        unawaited(_load());
      }
    }, onError: (Object _) {});
    unawaited(_load());
  }

  void _onChanged() {
    if (mounted) {
      unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    final owner = AuthService.currentUser?.id;
    final request = ++_request;
    if (_owner != owner) {
      setState(() {
        _owner = owner;
        _cart = null;
      });
    }
    if (owner == null) {
      return;
    }
    try {
      final cart = await CartService.read(owner);
      if (mounted &&
          request == _request &&
          AuthService.currentUser?.id == owner) {
        setState(() => _cart = cart);
      }
    } catch (_) {
      if (mounted &&
          request == _request &&
          AuthService.currentUser?.id == owner) {
        // Don't claim that an unreadable cart is empty.
        setState(() => _cart = null);
      }
    }
  }

  @override
  void dispose() {
    _request++;
    WidgetsBinding.instance.removeObserver(this);
    CartService.revision.removeListener(_onChanged);
    _auth?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = _owner == AuthService.currentUser?.id ? _cart : null;
    return widget.builder(context, cart);
  }
}
