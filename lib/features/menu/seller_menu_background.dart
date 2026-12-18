import 'package:flutter/material.dart';

import '../../shared/app_background.dart';

class SellerMenuBackground extends StatelessWidget {
  const SellerMenuBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: MediaQuery.sizeOf(context).height,
        child: const IgnorePointer(
          child: AppBackground(
            variant: AppBackgroundVariant.abstractOverlay,
            child: SizedBox.expand(),
          ),
        ),
      ),
      SafeArea(top: false, child: child),
    ],
  );
}
