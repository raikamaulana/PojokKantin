import 'package:flutter/material.dart';

import '../../shared/app_background.dart';

class CatalogBackground extends StatelessWidget {
  const CatalogBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.hardEdge,
    children: [
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: MediaQuery.sizeOf(context).height,
        child: const IgnorePointer(
          child: AppBackground(
            variant: AppBackgroundVariant.abstractOverlay,
            overlayOpacity: .10,
            child: SizedBox.expand(),
          ),
        ),
      ),
      SafeArea(top: false, child: child),
    ],
  );
}
