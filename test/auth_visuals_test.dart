import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/route_names.dart';
import 'package:pojokkantin/core/theme.dart';
import 'package:pojokkantin/features/auth/login_page.dart';
import 'package:pojokkantin/features/auth/onboarding_page.dart';
import 'package:pojokkantin/features/auth/register_page.dart';
import 'package:pojokkantin/shared/app_background.dart';
import 'package:pojokkantin/shared/auth_entry_layout.dart';
import 'package:pojokkantin/shared/auth_visuals.dart';
import 'package:pojokkantin/shared/pojok_kantin_logo.dart';
import 'package:pojokkantin/core/constants/app_assets.dart';

void main() {
  testWidgets('brand logo uses the matching unmodified asset', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PojokKantinLogo(size: 60),
              PojokKantinLogo(size: 100, onDarkBackground: false),
            ],
          ),
        ),
      ),
    );
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(2));
    expect(
      (images[0].image as AssetImage).assetName,
      AppAssets.pojokKantinLogoLight,
    );
    expect(
      (images[1].image as AssetImage).assetName,
      AppAssets.pojokKantinLogoDark,
    );
    expect(images[0].fit, BoxFit.contain);
    expect(images[1].fit, BoxFit.contain);
    expect(images[0].color, isNull);
    expect(images[1].color, isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding scrolls on small screen and opens login', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 580));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const OnboardingPage(),
        routes: {
          AppRoutes.login: (_) => const LoginPage(),
          AppRoutes.onboarding: (_) => const OnboardingPage(),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PojokKantinLogo), findsOneWidget);
    await tester.ensureVisible(find.text('Mulai'));
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(PojokKantinLogo), findsOneWidget);
    expect(find.byType(AuthFormCard), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    final back = find.byTooltip('Kembali ke onboarding');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login opens registration and password remains masked', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const LoginPage(),
        routes: {AppRoutes.register: (_) => const RegisterPage()},
      ),
    );
    await tester.pumpAndSettle();
    final password = find.byType(TextField).at(1);
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.ensureVisible(find.byIcon(Icons.visibility_outlined));
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    await tester.ensureVisible(find.text('Daftar Akun'));
    await tester.tap(find.text('Daftar Akun'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.byType(PojokKantinLogo), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));
    final google = find.text('Daftar dengan Google');
    await tester.ensureVisible(google);
    expect(google, findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    final back = find.byTooltip('Kembali ke login');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(RegisterPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('background remains fixed while keyboard shrinks foreground', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Widget app(double inset) => MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          viewInsets: EdgeInsets.only(bottom: inset),
        ),
        child: child!,
      ),
      home: const Scaffold(
        resizeToAvoidBottomInset: false,
        body: AuthEntryViewport(
          child: AuthFormCard(
            child: Column(children: [
              TextField(),
              SizedBox(height: 350),
              Text('Bagian bawah'),
            ]),
          ),
        ),
      ),
    );

    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byType(AppBackground));
    final scrollBefore = tester.getSize(find.byType(SingleChildScrollView));
    await tester.pumpWidget(app(260));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(AppBackground)), before);
    expect(
      tester.getSize(find.byType(SingleChildScrollView)).height,
      lessThan(scrollBefore.height),
    );
    await tester.ensureVisible(find.text('Bagian bawah'));
    expect(tester.takeException(), isNull);
  });
}
