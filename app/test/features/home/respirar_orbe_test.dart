import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/features/home/home_screen.dart';

import '../../a11y/text_scale_harness.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Respirar: orbe parada, alvo >= 48dp e semantics de botao',
      (tester) async {
    final handle = tester.ensureSemantics();
    await renderizar(
      tester,
      const HomeScreen(),
      nome: 'home orbe',
      escala: 1.0,
      tamanho: const Size(360, 1600),
    );

    final alvo = find.bySemanticsLabel('Respirar um minuto, com o Salmo 46');
    expect(alvo, findsOneWidget);
    expect(tester.getSize(alvo).height, greaterThanOrEqualTo(48));

    // harness liga disableAnimations: orbe sem ticker, escala fixa.
    final escala = find.descendant(
        of: find.ancestor(
            of: find.text('Respirar um minuto'),
            matching: find.byType(InkWell)),
        matching: find.byType(Transform));
    final antes = tester.widget<Transform>(escala.first).transform;
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<Transform>(escala.first).transform, antes);
    expect(tester.binding.transientCallbackCount, 0);

    handle.dispose();
  });
}
