import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/data/dia_especial.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/data/providers/settings_provider.dart';
import 'package:salmos_app/features/salmos/leitura_salmo_screen.dart';

import '../../a11y/text_scale_harness.dart';

/// No dia especial o salmo dele age como Salmo do dia na leitura: reflexão
/// liberada e "Amanhã". O pessoal segue igual.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> abrir(WidgetTester t, int numero) async {
    final c = ProviderContainer(overrides: [
      ...overridesPadrao(),
      // overridesPadrao desliga o dia especial; aqui é 24/12.
      diaEspecialProvider
          .overrideWithValue(diaEspecialDe(DateTime(2026, 12, 24))),
      salmoDoDialProvider
          .overrideWith((ref) => SalmosFixture.repo.getSalmoPorNumero(23)),
      salmoDeAmanhaProvider
          .overrideWith((ref) => SalmosFixture.repo.getSalmoPorNumero(24)),
      avisosLiberadosProvider.overrideWith((ref) async => false),
    ]);
    addTearDown(c.dispose);
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 6000);
    addTearDown(t.view.reset);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: LeituraSalmoScreen(numero: numero)),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  final trancada = find.textContaining('Esta reflexão se');

  testWidgets('salmo especial: reflexão liberada, gravada, com "Amanhã"',
      (t) async {
    await abrir(t, 96);
    expect(find.text('Ler a reflexão'), findsOneWidget);
    expect(trancada, findsNothing);
    expect(find.text('Amanhã: Salmo 24'), findsOneWidget);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(AppConstants.prefUnlockedPsalms),
        containsAll(['23', '96']));
  });

  testWidgets('salmo pessoal segue igual no dia especial', (t) async {
    await abrir(t, 23);
    expect(find.text('Ler a reflexão'), findsOneWidget);
    expect(find.text('Amanhã: Salmo 24'), findsOneWidget);
  });

  testWidgets('outro salmo: trancado e sem "Amanhã"', (t) async {
    await abrir(t, 91);
    expect(trancada, findsOneWidget);
    expect(find.textContaining('Amanhã:'), findsNothing);
  });
}
