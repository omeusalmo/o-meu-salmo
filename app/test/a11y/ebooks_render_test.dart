import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/apoio/compra_service.dart';
import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/features/ebook/ebooks_screen.dart';

import '../features/home/home_fixtures.dart';
import '../shared/fake_compra.dart';
import 'text_scale_harness.dart';

class _Loja extends FakeCompraApoio {
  @override
  Future<List<ProdutoApoio>> produtosEbook() async => const [
        ProdutoApoio(
            id: 'ebook_05_noites',
            precoFormatado: 'R\$ 6,90',
            precoBruto: 6.9),
        ProdutoApoio(
            id: 'ebook_06_protecao',
            precoFormatado: 'R\$ 6,90',
            precoBruto: 6.9),
      ];
}

/// Goldens da biblioteca de e-books: Luto + um comprado + sequência em andamento.
///
///     flutter test --update-goldens test/a11y/ebooks_render_test.dart
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefEntitlements: ['ebook_06_protecao'],
    });
    ligarLojaFalsa();
  });
  tearDown(desligarLojaFalsa);

  for (final (modo, nomeModo) in [
    (ThemeMode.dark, 'escuro'),
    (ThemeMode.light, 'claro'),
  ]) {
    for (final escala in [1.0, 2.0]) {
      final r = escala == 1.0 ? '1x' : '2x';
      testWidgets('Biblioteca $nomeModo $r', (t) async {
        await renderizar(
          t,
          const EbooksScreen(),
          nome: 'biblioteca $nomeModo $r',
          escala: escala,
          modo: modo,
          tamanho: Size(360, escala == 1.0 ? 1500 : 3600),
          overrides: [
            ...overridesPadrao(),
            jornadaFalsa((ultimoDia: DateTime.now().difference(DateTime(1970)).inDays, dias: 3)),
            compraEbookProvider.overrideWithValue(() => _Loja()),
          ],
        );
        await expectLater(find.byType(EbooksScreen),
            matchesGoldenFile('goldens/ebooks_${nomeModo}_$r.png'));
      });
    }
  }
}
