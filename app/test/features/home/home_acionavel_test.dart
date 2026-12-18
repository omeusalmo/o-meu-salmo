import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/apoio/apoio_service.dart';
import 'package:salmos_app/features/home/home_screen.dart';
import 'package:salmos_app/shared/widgets/main_shell.dart';

import '../../a11y/text_scale_harness.dart';
import '../../shared/fake_compra.dart';
import 'home_fixtures.dart';

/// Todo botão anunciado na Home e na tab bar tem ação de toque (ver
/// botao_acionavel_test.dart para o porquê).
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  tearDown(desligarLojaFalsa);

  for (final modo in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Home com card de apoio, $modo', (t) async {
      SharedPreferences.setMockInitialValues(prefsDia8());
      ApoioService.instance = ApoioService();
      ligarLojaFalsa();
      final handle = t.ensureSemantics();
      await renderizar(
        t,
        const HomeScreen(),
        nome: 'home acionavel',
        escala: 1.0,
        modo: modo,
        tamanho: const Size(390, 1400),
        overrides: [...overridesPadrao(), salmoFixo()],
      );

      expect(find.text('Ansiedade'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget,
          reason: 'pré-condição: card de apoio visível');
      expect(botoesSemAcao(t), isEmpty);
      handle.dispose();
    });
  }

  testWidgets('MainTabBar', (t) async {
    final handle = t.ensureSemantics();
    await renderizar(
      t,
      Scaffold(
          bottomNavigationBar:
              MainTabBar(selectedIndex: 0, onSelected: (_) {})),
      nome: 'tabs acionavel',
      escala: 1.0,
    );
    expect(botoesSemAcao(t), isEmpty);
    expect(find.bySemanticsLabel('Início, guia 1 de 4'), findsOneWidget);
    handle.dispose();
  });
}
