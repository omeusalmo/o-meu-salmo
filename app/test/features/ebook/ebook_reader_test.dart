import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/constants/copy_ebook.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';
import 'package:salmos_app/features/ebook/ebook_reader_screen.dart';

import '../../a11y/text_scale_harness.dart';

void main() {
  setUpAll(carregarFontesReais);
  // O cache do rootBundle guarda o Future do teste anterior, preso no FakeAsync
  // dele: sem limpar, o 2º teste espera o asset para sempre.
  setUp(rootBundle.clear);

  testWidgets('continuar abre no 1º dia não lido; 2.0x sem quebra',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefEntitlements: [ebookGratisId],
      AppConstants.prefEbookAberto(ebookGratisId): true,
      AppConstants.prefEbookDiasLidos(ebookGratisId): ['1', '2'],
    });
    final res = <Resultado>[];
    for (final escala in [1.0, 2.0]) {
      res.add(await renderizar(
        tester,
        const EbookReaderScreen(id: ebookGratisId, origem: 'card_continuar'),
        nome: 'leitor',
        escala: escala,
      ));
      expect(find.textContaining('Dia 3'), findsOneWidget);
    }
    expect(escalaDoPrimeiroOverflow(res), isNull,
        reason: res.last.achados.join('\n'));
  });

  testWidgets('chegar ao fim do dia marca lido', (tester) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefEntitlements: [ebookGratisId],
    });
    await renderizar(
        tester, const EbookReaderScreen(id: ebookGratisId, origem: 'card_novo'),
        nome: 'leitor', escala: 1.0);
    Future<void> proxima() async {
      await tester
          .ensureVisible(find.text(CopyEbook.proximo, skipOffstage: false));
      await tester.pump();
      await tester.tap(find.text(CopyEbook.proximo));
      await tester.pump();
      await tester.pump();
    }

    // Abertura e "Antes de começar" não são dias; o Dia 1 é a 3ª página.
    await proxima();
    await proxima();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.prefEbookAberto(ebookGratisId)), isTrue);
    expect(prefs.getStringList(AppConstants.prefEbookDiasLidos(ebookGratisId)),
        isNull);
    expect(find.textContaining('Dia 1 '), findsOneWidget);
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -6000));
    await tester.pump();
    expect(prefs.getStringList(AppConstants.prefEbookDiasLidos(ebookGratisId)),
        ['1']);
  });

  testWidgets('sem entitlement: aviso, sem conteúdo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await renderizar(
        tester, const EbookReaderScreen(id: ebookGratisId, origem: 'link'),
        nome: 'leitor', escala: 1.0);
    expect(find.text(CopyEbook.naoLiberado), findsOneWidget);
  });
}
