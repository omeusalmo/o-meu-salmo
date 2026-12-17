import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/features/compositor/compositor_screen.dart';

void main() {
  Future<void> pump(WidgetTester t,
      {required bool status, required double scale}) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp5),
          child: Align(
            alignment: Alignment.topLeft,
            child: FormatoSelector(status: status, onChanged: (_) {}),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
  }

  Size chip(WidgetTester t, String label) => t.getSize(find
      .ancestor(of: find.text(label), matching: find.byType(AnimatedContainer))
      .first);

  for (final scale in [1.0, 2.0]) {
    testWidgets(
        '320dp, fonte ${scale}x: sem overflow, chips compactos e largura estável',
        (t) async {
      await pump(t, status: false, scale: scale);
      expect(t.takeException(), isNull);
      final q1 = chip(t, 'Quadrado');
      final s1 = chip(t, 'Status 9:16');
      const livre = 320 - 2 * AppTheme.sp5;
      expect(q1.width, lessThan(livre));
      expect(s1.width, lessThan(livre));
      expect(q1.height, greaterThanOrEqualTo(48));

      await pump(t, status: true, scale: scale);
      expect(t.takeException(), isNull);
      expect(chip(t, 'Quadrado'), q1);
      expect(chip(t, 'Status 9:16'), s1);
    });
  }
}
