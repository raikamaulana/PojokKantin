import 'package:flutter/material.dart';

class GoogleSignInButton extends StatelessWidget {
  static const logoAsset = 'assets/images/logo/google_logo.png';

  final VoidCallback? onPressed;
  final bool isLoading;
  final String label;

  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
    this.label = 'Masuk dengan Google',
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: isLoading ? null : onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF3C4043),
        side: const BorderSide(color: Color(0xFFDADCE0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Image.asset(
              logoAsset,
              width: 20,
              height: 20,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) {
                // Button remains functional before the real logo is installed.
                return const Icon(Icons.login_rounded, size: 20);
              },
            ),
      label: Text(
        isLoading ? 'Menghubungkan...' : label,
        textAlign: TextAlign.center,
      ),
    );
  }
}
