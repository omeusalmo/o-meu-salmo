import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/data/models/salmo.dart';
import 'package:salmos_app/features/compositor/compositor_screen.dart';

const _longo =
    'dos homens, pela tua mão, Senhor, dos homens do mundo, cujo quinhão está nesta vida. '
    'Enche-lhes o ventre da tua ira entesourada. Fartem-se dela os seus filhos, '
    'e dêem ainda os sobejos por herança aos seus pequeninos.';

void main() {
  Future<void> pump(WidgetTester t, Widget child, double scale) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
    ));
    await t.pump();
  }

  const salmo = Salmo(
      numero: 17,
      titulo: 't',
      traducao: 'x',
      versiculos: [_longo],
      temas: [],
      audio: '');

  for (final scale in [1.0, 2.0]) {
    testWidgets('Fundo chips 320dp fonte ${scale}x sem overflow', (t) async {
      await pump(t, const FundoChips(), scale);
      expect(t.takeException(), isNull);
    });
    for (final status in [false, true]) {
      testWidgets('ShareCard status=$status fonte ${scale}x sem overflow',
          (t) async {
        await pump(
            t,
            SizedBox(
              width: status ? 300 : 280,
              height: status ? 300 * 16 / 9 : 280,
              child: const ShareCard(
                  salmo: salmo, versicoloIdx: 0, fundo: Color(0xFF000000)),
            ),
            scale);
        expect(t.takeException(), isNull);
      });
    }
  }

  for (final status in [false, true]) {
    testWidgets('verso 17:14 status=$status ocupa >= 80% da largura útil',
        (t) async {
      await pump(
          t,
          SizedBox(
            width: kCardLargura,
            height: status ? kCardAltura916 : kCardLargura,
            child: const ShareCard(
                salmo: salmo, versicoloIdx: 0, fundo: Color(0xFF000000)),
          ),
          1.0);
      final largura = t.getRect(find.byKey(const Key('share_verse'))).width;
      final fonte =
          t.widget<Text>(find.byKey(const Key('share_verse'))).style!.fontSize;
      expect(largura, greaterThanOrEqualTo((kCardLargura - 64) * 0.8));
      expect(fonte, inInclusiveRange(14, 22));
      expect(t.takeException(), isNull);
    });
  }
}
