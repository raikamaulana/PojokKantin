import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/features/menu/catalog_menu_grid.dart';
import 'package:pojokkantin/shared/app_network_image.dart';

import 'catalog_menu_test.dart' as fixtures;

void main() {
  testWidgets('kartu menu satu kolom dengan foto memenuhi sisi kiri', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final first = fixtures.item(
      '1',
      'Nasi Ayam',
      15000,
      description: 'Nasi hangat dan ayam.',
    );
    final duplicate = fixtures.item(
      '2',
      'Nasi Ayam',
      15000,
      description: 'Nasi hangat dan ayam.',
    );
    String? selectedId;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: CatalogMenuGrid(
              menus: [first, duplicate],
              onTap: (id) => selectedId = id,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 menu'), findsOneWidget);
    expect(find.byType(CatalogMenuCard), findsOneWidget);
    final card = tester.getRect(find.byType(CatalogMenuCard));
    final photo = tester.getRect(find.byType(AppNetworkImage));
    expect(photo.left, closeTo(card.left, 1));
    expect(photo.top, closeTo(card.top, 1));
    expect(photo.bottom, closeTo(card.bottom, 1));
    expect(photo.width, lessThan(card.width));
    await tester.tap(find.text('Nasi Ayam'));
    expect(selectedId, '1');
  });
}
