import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
