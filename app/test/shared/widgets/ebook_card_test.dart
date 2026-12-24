import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/copy_ebook.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';
import 'package:salmos_app/data/providers/ebook_provider.dart';
import 'package:salmos_app/shared/widgets/ebook_card.dart';

import '../../a11y/text_scale_harness.dart';

/// Os 5 estados do card a 1.0x e 2.0x, escuro e claro, em tela pequena:
/// sem overflow, sem texto cortado, alvo >= 48dp e um nó de botão com ação.
void main() {
  setUpAll(carregarFontesReais);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final casos = <String, EbookCardHome Function(void Function(String))>{
    'bloqueado': (f) => EbookCardHome(
        ebook: ebookPorId(ebookManhasId)!,
        estado: EstadoEbook.bloqueado,
        sequencia: 0,
        leuHoje: false,
        proximoDia: 1,
        onAbrir: f),
    'progresso': (f) => EbookCardHome(
        ebook: ebookPorId(ebookManhasId)!,
        estado: EstadoEbook.progresso,
        sequencia: 3,
        leuHoje: true,
        proximoDia: 1,
        onAbrir: f),
    'progresso14': (f) => EbookCardHome(
        ebook: ebookPorId(ebookGratisId)!,
        estado: EstadoEbook.progresso,
        sequencia: 9,
        leuHoje: true,
        proximoDia: 1,
        onAbrir: f,
        onVerTodos: () {}),
    'novo': (f) => EbookCardHome(
        ebook: ebookPorId(ebookManhasId)!,
        estado: EstadoEbook.novo,
        sequencia: 7,
        leuHoje: true,
        proximoDia: 1,
        celebrar: true,
        onAbrir: f),
    'liberado': (f) => EbookCardHome(
        ebook: ebookPorId(ebookManhasId)!,
        estado: EstadoEbook.liberado,
        sequencia: 0,
        leuHoje: false,
        proximoDia: 4,
        onAbrir: f),
    'lido': (f) => EbookCardHome(
        ebook: ebookPorId(ebookManhasId)!,
        estado: EstadoEbook.lido,
        sequencia: 0,
        leuHoje: false,
        proximoDia: 1,
        onAbrir: f),
  };

  for (final MapEntry(key: nome, value: criar) in casos.entries) {
    for (final modo in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('$nome ${modo.name}: 2.0x sem quebra, alvo 48dp',
          (tester) async {
        final res = <Resultado>[];
        for (final escala in [1.0, 2.0]) {
          res.add(await renderizar(
            tester,
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: criar((_) {}),
              ),
            ),
            nome: 'ebook_card_$nome',
            escala: escala,
            tamanho: kTelaPequena,
            modo: modo,
          ));
          final card = tester.getSize(find.byType(EbookCardHome));
          expect(card.height, greaterThanOrEqualTo(48));
          expect(botoesSemAcao(tester), isEmpty);
        }
        expect(escalaDoPrimeiroOverflow(res), isNull,
            reason: res.last.achados.join('\n'));
      });
    }
  }

  testWidgets('novo: toque abre o leitor com a origem', (tester) async {
    String? origem;
    await renderizar(tester, Scaffold(body: casos['novo']!((o) => origem = o)),
        nome: 'novo', escala: 1.0);
    await tester.tap(find.byType(EbookCardHome));
    expect(origem, 'card_novo');
  });

  testWidgets('bloqueado: toque abre a explicação', (tester) async {
    await renderizar(tester,
        Scaffold(body: casos['bloqueado']!((_) => fail('não abre leitor'))),
        nome: 'bloq', escala: 1.0);
    await tester.tap(find.byType(EbookCardHome));
    await tester.pumpAndSettle();
    expect(find.text(CopyEbook.sheetCorpo(7)), findsOneWidget);
  });
}
