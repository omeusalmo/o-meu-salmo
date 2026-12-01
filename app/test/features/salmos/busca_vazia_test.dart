import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/features/salmos/todos_salmos_screen.dart';

import '../../a11y/text_scale_harness.dart';

/// A busca vazia perguntava "Tente uma emoção?", mas buscar emoção não acha
/// nada. O caminho que funciona é Coleções.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  testWidgets('sem resultado: leva a Coleções, em 2.0x e tela pequena',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1.0;
    // 320x640 menos o teclado aberto.
    t.view.physicalSize = const Size(320, 420);
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const TodosSalmosScreen()),
      GoRoute(path: '/colecoes', builder: (_, __) => const Text('coleções')),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: overridesPadrao(),
      child: MaterialApp.router(routerConfig: router),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField), 'zzzz');
    await t.pump(const Duration(seconds: 1));

    expect(find.text('Tente uma emoção?'), findsNothing);
    final botao = find.widgetWithText(TextButton, 'Ver coleções');
    await t.ensureVisible(botao);
    await t.pump();
    expect(t.getSize(botao).height, greaterThanOrEqualTo(48));
    expect(t.takeException(), isNull);

    await t.tap(botao);
    await t.pumpAndSettle();
    expect(find.text('coleções'), findsOneWidget);
  });
}
