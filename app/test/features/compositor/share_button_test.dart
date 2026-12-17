import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/data/models/salmo.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/features/compositor/compositor_screen.dart';

void main() {
  Future<void> monta(WidgetTester t, bool preparing, VoidCallback onTap) =>
      t.pumpWidget(MaterialApp(
        home: Scaffold(body: ShareButton(preparing: preparing, onTap: onTap)),
      ));

  testWidgets('ocioso: "Enviar" e toque dispara', (t) async {
    var n = 0;
    await monta(t, false, () => n++);
    expect(find.text('Enviar'), findsOneWidget);
    await t.tap(find.text('Enviar'));
    expect(n, 1);
  });

  testWidgets('gerando: "Preparando imagem…", sem toque duplo, liveRegion',
      (t) async {
    var n = 0;
    await monta(t, true, () => n++);
    expect(find.text('Preparando imagem…'), findsOneWidget);
    expect(find.text('Enviar'), findsNothing);
    await t.tap(find.text('Preparando imagem…'));
    expect(n, 0);
    final sem = t.getSemantics(find.byType(ShareButton));
    expect(sem.label, 'Preparando imagem…');
    expect(sem.flagsCollection.isLiveRegion, isTrue);
  });

  testWidgets('spinner >= 16 e centrado com o texto', (t) async {
    await monta(t, true, () {});
    final sp = t.getRect(find.byKey(const Key('share_spinner')));
    final tx = t.getRect(find.text('Preparando imagem…'));
    expect(sp.width, greaterThanOrEqualTo(16));
    expect((sp.center.dy - tx.center.dy).abs(), lessThan(2));
  });

  Future<void> abre(WidgetTester t, Size tela, {bool status = true}) async {
    t.view.physicalSize = tela;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        salmoDetalheProvider(1).overrideWith((ref) async => const Salmo(
            numero: 1,
            titulo: 't',
            traducao: 'x',
            versiculos: ['v'],
            temas: [],
            audio: '')),
      ],
      child: const MaterialApp(home: CompositorScreen(numero: 1)),
    ));
    await t.pumpAndSettle();
    if (status) {
      await t.tap(find.text('Status 9:16'));
      await t.pumpAndSettle();
    }
  }

  testWidgets('prévia 9:16 <= 55% da área em 412x915', (t) async {
    await abre(t, const Size(412, 915));
    final previa = t.getSize(find
        .ancestor(of: find.byType(ShareCard), matching: find.byType(FittedBox))
        .first);
    expect(previa.height, lessThanOrEqualTo(915 * 0.55));
    expect(previa.width / previa.height, closeTo(9 / 16, 0.001));
    expect(t.getRect(find.byType(FundoChips)).bottom,
        lessThan(t.getRect(find.byType(ShareButton)).top));
  });

  testWidgets('card tem o mesmo tamanho lógico com tela pequena e grande',
      (t) async {
    for (final tela in [const Size(412, 915), const Size(800, 1600)]) {
      await abre(t, tela);
      expect(t.getSize(find.byType(ShareCard)),
          const Size(kCardLargura, kCardAltura916));
      await t.tap(find.text('Quadrado'));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(ShareCard)),
          const Size(kCardLargura, kCardLargura));
    }
  });
}
