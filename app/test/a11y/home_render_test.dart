import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/apoio/apoio_service.dart';
import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:salmos_app/features/home/home_screen.dart';

import '../features/home/home_fixtures.dart';
import '../shared/fake_compra.dart';
import 'text_scale_harness.dart';

/// Goldens da Home 390x844 (aparelho do mock). Data e Salmo fixos.
///
///     flutter test --update-goldens test/a11y/home_render_test.dart
void main() {
  final hoje = diaCivil(DateTime.now());

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefNotificationEnabled: false,
    });
    ApoioService.instance = ApoioService();
    ligarLojaFalsa();
    agoraHome = () => DateTime(2026, 12, 18);
  });

  tearDown(() {
    agoraHome = DateTime.now;
    desligarLojaFalsa();
  });

  Future<void> golden(
    WidgetTester t,
    String arquivo, {
    ThemeMode modo = ThemeMode.light,
    Size tamanho = const Size(390, 844),
    double dpr = 1.0,
    int dias = 0,
    bool leu = false,
  }) async {
    await renderizar(
      t,
      const HomeScreen(),
      nome: arquivo,
      escala: 1.0,
      modo: modo,
      tamanho: tamanho,
      overrides: [
        ...overridesPadrao(),
        salmoFixo(),
        jornadaFalsa((ultimoDia: leu ? hoje : hoje - 1, dias: dias)),
      ],
    );
    if (dpr != 1.0) {
      t.view.physicalSize = tamanho * dpr;
      t.view.devicePixelRatio = dpr;
      await t.pump();
    }
    await expectLater(
        find.byType(HomeScreen), matchesGoldenFile('goldens/$arquivo.png'));
  }

  testWidgets('home_dia1_claro', (t) => golden(t, 'home_dia1_claro'));

  testWidgets('home_dia1_escuro',
      (t) => golden(t, 'home_dia1_escuro', modo: ThemeMode.dark));

  testWidgets(
      'home_lido_streak5_escuro',
      (t) => golden(t, 'home_lido_streak5_escuro',
          modo: ThemeMode.dark, leu: true, dias: 5));

  testWidgets('home_dia8_apoio_claro', (t) async {
    SharedPreferences.setMockInitialValues(prefsDia8());
    ApoioService.instance = ApoioService();
    await golden(t, 'home_dia8_apoio_claro', tamanho: const Size(390, 1200));
  });

  testWidgets('home_dia1_claro_2x',
      (t) => golden(t, 'home_dia1_claro_2x', dpr: 2.0));
}
