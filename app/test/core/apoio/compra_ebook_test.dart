import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:salmos_app/core/apoio/compra_service.dart';

import '../../shared/fake_loja_play.dart';

/// Billing dos e-books (não consumíveis) no nível do `purchaseStream`, com o
/// `FakeLojaPlay`. Nunca o `FakeCompraApoio`: ele fica acima do protocolo.
void main() {
  late FakeLojaPlay loja;
  late ConsumoFalso consumo;
  late CompraApoioPlay servico;
  late List<(String, String)> liberados;

  setUp(() {
    loja = FakeLojaPlay()
      ..catalogo = [
        produtoFalso('ebook_06_protecao', 6.9),
        produtoFalso('ebook_05_noites', 6.9),
      ];
    consumo = ConsumoFalso();
    liberados = [];
    servico = CompraApoioPlay(
      loja: loja,
      consumir: consumo.call,
      aoLiberarEbook: (id, origem) async => liberados.add((id, origem)),
    );
  });

  tearDown(() async {
    servico.dispose();
    await loja.fechar();
  });

  Future<ProdutoApoio> ligado(String id) async {
    final lista = await servico.produtosEbook();
    await pumpEventQueue();
    return lista.firstWhere((p) => p.id == id);
  }

  test('compra de e-book usa buyNonConsumable, libera, reconhece e NÃO consome',
      () async {
    final produto = await ligado('ebook_06_protecao');
    final futuro = servico.comprar(produto);
    await pumpEventQueue();
    expect(loja.naoConsumiveis, ['ebook_06_protecao']);
    expect(loja.lancadas, isEmpty);

    loja.emitir([
      compraReal(produtoId: 'ebook_06_protecao', status: PurchaseStatus.purchased),
    ]);
    final r = await futuro.timeout(const Duration(seconds: 1));

    expect(r.resultado, ResultadoApoio.concluido);
    expect(liberados, [('ebook_06_protecao', 'compra')]);
    expect(loja.reconhecidas, ['token-1']);
    expect(consumo.tokens, isEmpty);
  });

  test('restored no launch libera sem sheet e sem consumir', () async {
    await servico.produtosEbook();
    await pumpEventQueue();
    loja.emitir([
      compraReal(
        produtoId: 'ebook_05_noites',
        status: PurchaseStatus.restored,
        reconhecida: true,
      ),
    ]);
    await pumpEventQueue();
    expect(liberados, [('ebook_05_noites', 'restauracao')]);
    expect(consumo.tokens, isEmpty);
  });

  test('cancelar não libera e não pendura', () async {
    final produto = await ligado('ebook_05_noites');
    final futuro = servico.comprar(produto);
    await pumpEventQueue();
    loja.emitir([
      compraSintetica(PurchaseStatus.canceled,
          codigoBilling: BillingResponse.userCanceled),
    ]);
    final r = await futuro.timeout(const Duration(seconds: 1));
    expect(r.resultado, ResultadoApoio.cancelado);
    expect(liberados, isEmpty);
  });

  test('apoio_10 libera 05 e 06 e consome o apoio', () async {
    loja.catalogo = [produtoFalso('apoio_10', 10)];
    final p = (await servico.produtos()).single;
    await pumpEventQueue();
    final futuro = servico.comprar(p);
    await pumpEventQueue();
    loja.emitir([
      compraReal(produtoId: 'apoio_10', status: PurchaseStatus.purchased),
    ]);
    await futuro.timeout(const Duration(seconds: 1));
    expect(liberados, [
      ('ebook_05_noites', 'apoio'),
      ('ebook_06_protecao', 'apoio'),
    ]);
    expect(consumo.tokens, ['token-1']);
  });

  test('apoio_25 também libera; apoio_2 e apoio_5 não liberam nada', () async {
    loja.catalogo = [
      produtoFalso('apoio_25', 25),
      produtoFalso('apoio_2', 2),
      produtoFalso('apoio_5', 5),
    ];
    await servico.produtos();
    await pumpEventQueue();
    for (final id in ['apoio_2', 'apoio_5']) {
      loja.emitir([compraReal(produtoId: id, status: PurchaseStatus.restored)]);
      await pumpEventQueue();
    }
    expect(liberados, isEmpty);
    loja.emitir([compraReal(produtoId: 'apoio_25', status: PurchaseStatus.restored)]);
    await pumpEventQueue();
    expect(liberados.map((e) => e.$1), ['ebook_05_noites', 'ebook_06_protecao']);
  });

  test('itemAlreadyOwned em e-book dispara restore, que libera', () async {
    final produto = await ligado('ebook_06_protecao');
    final antes = loja.restauracoes;
    final futuro = servico.comprar(produto);
    await pumpEventQueue();
    loja.emitir([
      compraSintetica(PurchaseStatus.error,
          codigoBilling: BillingResponse.itemAlreadyOwned),
    ]);
    await futuro.timeout(const Duration(seconds: 1));
    expect(loja.restauracoes, antes + 1);
    // O restore devolve a compra pelo stream.
    loja.emitir([
      compraReal(
          produtoId: 'ebook_06_protecao',
          status: PurchaseStatus.restored,
          reconhecida: true),
    ]);
    await pumpEventQueue();
    expect(liberados, [('ebook_06_protecao', 'restauracao')]);
    expect(consumo.tokens, isEmpty);
  });

  test('pendente não libera', () async {
    final produto = await ligado('ebook_05_noites');
    final futuro = servico.comprar(produto);
    await pumpEventQueue();
    loja.emitir([
      compraReal(
        produtoId: 'ebook_05_noites',
        status: PurchaseStatus.pending,
        estado: PurchaseStateWrapper.pending,
      ),
    ]);
    await futuro.timeout(const Duration(seconds: 1));
    expect(liberados, isEmpty);
  });

  test('loja sem resposta: nenhum e-book à venda', () async {
    loja.disponivel = false;
    expect(await servico.produtosEbook(), isEmpty);
  });

  test('restaurar chama restorePurchases', () async {
    expect(await servico.restaurar(), isTrue);
    expect(loja.restauracoes, greaterThan(0));
  });
}
