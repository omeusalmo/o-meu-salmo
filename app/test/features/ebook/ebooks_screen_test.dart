import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/apoio/compra_service.dart';
import 'package:salmos_app/core/constants/app_constants.dart';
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
        tamanho: const Size(360, 3000),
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
    expect(find.text('Salmos para atravessar o luto'), findsOneWidget);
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
    expect(find.text('Salmos para atravessar o luto'), findsOneWidget);
  });

  group('seções da biblioteca', () {
    const duas = [
      ProdutoApoio(
          id: 'ebook_05_noites', precoFormatado: 'R\$ 6,90', precoBruto: 6.9),
      ProdutoApoio(
          id: 'ebook_06_protecao', precoFormatado: 'R\$ 6,90', precoBruto: 6.9),
    ];

    late WidgetTester tt;
    Offset topo(Finder f) => tt.getTopLeft(f);
    bool acima(Finder a, Finder b) => topo(a).dy < topo(b).dy;

    testWidgets('só Luto: biblioteca com estado vazio, depois liberar e loja',
        (t) async {
      tt = t;
      await abrir(t, duas);
      expect(find.text(CopyEbook.secaoSua), findsOneWidget);
      expect(find.text(CopyEbook.secaoSuaVazia), findsOneWidget);
      expect(find.text(CopyEbook.secaoLiberar), findsOneWidget);
      expect(find.text(CopyEbook.secaoLoja), findsOneWidget);
      expect(acima(find.text(CopyEbook.secaoSua),
          find.text('Salmos para atravessar o luto')), isTrue);
      expect(acima(find.text('Salmos para atravessar o luto'),
          find.text(CopyEbook.secaoLiberar)), isTrue);
      expect(acima(find.text(CopyEbook.secaoLiberar),
          find.text(CopyEbook.secaoLoja)), isTrue);
    });

    testWidgets('comprado migra para a biblioteca; sem vazio; sem loja vazia',
        (t) async {
      tt = t;
      SharedPreferences.setMockInitialValues({
        AppConstants.prefEntitlements: ['ebook_05_noites', 'ebook_06_protecao'],
      });
      await abrir(t, duas);
      expect(find.text(CopyEbook.secaoSuaVazia), findsNothing);
      expect(find.text(CopyEbook.secaoLoja), findsNothing);
      expect(find.text(CopyEbook.comprado), findsNWidgets(2));
      expect(acima(find.text('Salmos para dormir em paz'),
          find.text(CopyEbook.secaoLiberar)), isTrue);
    });

    testWidgets('títulos de seção são cabeçalhos para leitor de tela',
        (t) async {
      final h = t.ensureSemantics();
      await abrir(t, duas);
      for (final titulo in [
        CopyEbook.secaoSua,
        CopyEbook.secaoLiberar,
        CopyEbook.secaoLoja
      ]) {
        expect(t.getSemantics(find.text(titulo)),
            matchesSemantics(label: titulo, isHeader: true));
      }
      h.dispose();
    });
  });

  for (final modo in ThemeMode.values.where((m) => m != ThemeMode.system)) {
    testWidgets('sem overflow nem texto cortado a 2.0x ($modo)', (t) async {
      final r = await abrir(t, so06, escala: 2.0, modo: modo);
      expect(r.achados, isEmpty, reason: '${r.achados}');
    });
  }
}
