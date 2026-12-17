
import 'package:flutter/material.dart';

import '../core/models/image_config.dart';
import '../core/services/storage_service.dart';
import '../core/theme.dart';

class AppNetworkImage extends StatefulWidget {
  final String? path;
  final AppImageType type;

  final double? width;
  final double? height;

  final BoxFit fit;
  final IconData? placeholderIcon;
  final Color backgroundColor;

  const AppNetworkImage({
    super.key,
    required this.path,
    required this.type,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholderIcon,
    this.backgroundColor = AppTheme.tint,
  });

  @override
  State<AppNetworkImage> createState() =>
      _AppNetworkImageState();
}

class _AppNetworkImageState
    extends State<AppNetworkImage> {
  Future<String?>? _imageUrlFuture;

  @override
  void initState() {
    super.initState();
    _prepareImage();
  }

  @override
  void didUpdateWidget(
    covariant AppNetworkImage oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.path != widget.path ||
        oldWidget.type != widget.type) {
      _prepareImage();
    }
  }

  void _prepareImage() {
    _imageUrlFuture = _resolveImageUrl();
  }

  Future<String?> _resolveImageUrl() async {
    final path = widget.path;

    if (path == null || path.trim().isEmpty) {
      return null;
    }

    if (widget.type == AppImageType.profile) {
      return await StorageService
          .getProfileSignedUrl(path);
    }

    return StorageService.getPublicImageUrl(
      type: widget.type,
      path: path,
    );
  }

  IconData get _defaultIcon {
    switch (widget.type) {
      case AppImageType.profile:
        return Icons.person_rounded;

      case AppImageType.kantin:
        return Icons.storefront_outlined;

      case AppImageType.menu:
        return Icons.restaurant_outlined;
    }
  }

  Widget _placeholder({
    bool isLoading = false,
  }) {
    return Container(
      color: widget.backgroundColor,
      alignment: Alignment.center,

      child: isLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppTheme.primary,
              ),
            )
          : Icon(
              widget.placeholderIcon ?? _defaultIcon,
              color: AppTheme.primary,
              size: 42,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,

      child: FutureBuilder<String?>(
        future: _imageUrlFuture,

        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return _placeholder(isLoading: true);
          }

          if (snapshot.hasError ||
              snapshot.data == null) {
            return _placeholder();
          }

          return Image.network(
            snapshot.data!,

            width: widget.width,
            height: widget.height,
            fit: widget.fit,

            loadingBuilder: (
              context,
              child,
              loadingProgress,
            ) {
              if (loadingProgress == null) {
                return child;
              }

              return _placeholder(isLoading: true);
            },

            errorBuilder: (
              context,
              error,
              stackTrace,
            ) {
              return _placeholder();
            },
          );
        },
      ),
    );
  }
}
