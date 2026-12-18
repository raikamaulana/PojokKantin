import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/route_names.dart';
import '../../core/theme.dart';
import '../../shared/auth_entry_layout.dart';
import '../../shared/auth_visuals.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: AuthEntryViewport(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthEntryHero(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthWordmark(size: 132),
                      const SizedBox(height: 25),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: AspectRatio(
                          aspectRatio: 1.4,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'assets/images/kantin/kantin-bunda.jpeg',
                                fit: BoxFit.cover,
                                semanticLabel: 'Kantin kampus UNSIKA',
                                errorBuilder: (context, error, stackTrace) {
                                  return const ColoredBox(
                                    color: AppTheme.tint,
                                    child: Icon(
                                      Icons.storefront_rounded,
                                      size: 76,
                                      color: AppTheme.primary,
                                    ),
                                  );
                                },
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.center,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Color(0xBF260809)],
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 14,
                                left: 14,
                                right: 14,
                                child: Text(
                                  'Kantin Belakang UNSIKA',
                                  style: AppTypography.cardTitle.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AuthEntryPanel(
              child: AuthFormCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Jajan di kampus,\nlebih praktis.',
                      style: AppTypography.hero.copyWith(
                        color: AppTheme.deepMaroon,
                        fontSize: 29,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Pesan makanan dan minuman favoritmu sebelum sampai di kantin. Pilih waktu ambil, lalu pantau status pesananmu.',
                      style: AppTypography.body.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        Navigator.pushReplacementNamed(context, AppRoutes.login);
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Mulai'),
                          SizedBox(width: 10),
                          Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
