import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/features/compositor/compositor_screen.dart';

void main() {
  testWidgets(
      'FundoChips escuro: toda amostra tem borda >= 3:1 e só a selecionada tem check',
      (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(
          backgroundColor: AppColors.nightBase, body: FundoChips(selected: 1)),
    ));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final bordas = t
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((c) =>
            ((c.decoration as BoxDecoration).border as Border).top.color);
    for (final b in bordas) {
      final l1 = AppColors.nightBase.computeLuminance() + 0.05;
      final l2 = b.computeLuminance() + 0.05;
      expect(l2 / l1, greaterThanOrEqualTo(3));
    }
  });
}
