import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/apoio/compra_service.dart';
import 'package:salmos_app/core/constants/copy_ebook.dart';
import 'package:salmos_app/features/ebook/ebooks_screen.dart';

import '../../a11y/text_scale_harness.dart';
import '../../shared/fake_compra.dart';

class _Loja extends FakeCompraApoio {
  _Loja(this.ebooks);
  final List<ProdutoApoio> ebooks;

  @override
  Future<List<ProdutoApoio>> produtosEbook() async => ebooks;
}

void main() {
  setUpAll(carregarFontesReais);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Resultado> abrir(WidgetTester t, List<ProdutoApoio> loja,
          {double escala = 1.0, ThemeMode modo = ThemeMode.dark}) =>
      renderizar(
        t,
        const EbooksScreen(),
        nome: 'ebooks',
        escala: escala,
        modo: modo,
        overrides: [
          ...overridesPadrao(),
          compraEbookProvider.overrideWithValue(() => _Loja(loja)),
        ],
      );

  const so06 = [
    ProdutoApoio(
        id: 'ebook_06_protecao',
        precoFormatado: 'R\$ 6,90 (loja)',
        precoBruto: 6.9),
  ];

  testWidgets('Luto aberto sem preço; pago só se a loja devolve, com o preço dela',
      (t) async {
    await abrir(t, so06);
    expect(find.text('Salmos para o luto'), findsOneWidget);
    expect(find.text(CopyEbook.abertoParaTodos), findsOneWidget);
    // Preço vem da loja, nunca fixo no código.
    expect(find.text(CopyEbook.precoCta('R\$ 6,90 (loja)')), findsOneWidget);
    // 05 e 03 não vieram da loja (toggle desligado): não aparecem.
    expect(find.text('Salmos para dormir em paz'), findsNothing);
    expect(find.text('Quaresma com os Salmos'), findsNothing);
    // Grátis bloqueado mostra a meta.
    expect(find.text(CopyEbook.liberaEm(14)), findsOneWidget);
    expect(find.text(CopyEbook.liberaEm(7)), findsOneWidget);
  });

  testWidgets('loja fora do ar: nenhum pago, grátis e luto seguem', (t) async {
    await abrir(t, const []);
    expect(find.textContaining('Liberar por'), findsNothing);
    expect(find.text('Salmos para o luto'), findsOneWidget);
  });

  for (final modo in ThemeMode.values.where((m) => m != ThemeMode.system)) {
    testWidgets('sem overflow nem texto cortado a 2.0x ($modo)', (t) async {
      final r = await abrir(t, so06, escala: 2.0, modo: modo);
      expect(r.achados, isEmpty, reason: '${r.achados}');
    });
  }
}
