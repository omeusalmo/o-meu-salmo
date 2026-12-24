import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/features/salmos/leitura_salmo_screen.dart';
import 'package:salmos_app/shared/widgets/main_shell.dart';

import '../../a11y/text_scale_harness.dart';

/// Quem chega por notificação, widget ou link nunca monta a Home. O desbloqueio
/// da reflexão do Salmo do dia tem de valer mesmo assim.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Dia controlado pelo teste: trocar o state é "virar o dia".
  final dia = StateProvider<int>((_) => 23);

  Future<ProviderContainer> abrir(WidgetTester t, Widget tela) async {
    final c = ProviderContainer(overrides: [
      ...overridesPadrao(),
      salmoDoDialProvider.overrideWith((ref) {
        final n = ref.watch(dia);
        return SalmosFixture.repo.getSalmoPorNumero(n);
      }),
    ]);
    addTearDown(c.dispose);
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 6000);
    addTearDown(t.view.reset);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: tela),
    ));
    return c;
  }

  Future<void> assentar(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  List<String> gravados(SharedPreferences p) =>
      p.getStringList(AppConstants.prefUnlockedPsalms) ?? [];

  final trancada = find.textContaining('Esta reflexão se');

  testWidgets('Salmo do dia aberto direto: reflexão liberada e gravada',
      (t) async {
    await abrir(t, const LeituraSalmoScreen(numero: 23));
    await assentar(t);

    expect(find.text('Ler a reflexão'), findsOneWidget);
    expect(trancada, findsNothing);
    expect(gravados(await SharedPreferences.getInstance()), ['23']);
  });

  testWidgets('outro Salmo continua trancado', (t) async {
    await abrir(t, const LeituraSalmoScreen(numero: 91));
    await assentar(t);

    expect(trancada, findsOneWidget);
    expect(find.text('Ler a reflexão'), findsNothing);
    expect(gravados(await SharedPreferences.getInstance()), ['23'],
        reason: 'só o Salmo do dia entra, nunca o que foi aberto');
  });

  testWidgets('enquanto carrega, nunca pisca o estado trancado', (t) async {
    await abrir(t, const LeituraSalmoScreen(numero: 23));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 5));
      expect(trancada, findsNothing, reason: 'quadro $i');
    }
    expect(find.text('Ler a reflexão'), findsOneWidget);
  });

  testWidgets('virada do dia: libera o novo e mantém o de ontem', (t) async {
    final c = await abrir(t, const LeituraSalmoScreen(numero: 91));
    await assentar(t);
    expect(trancada, findsOneWidget);

    c.read(dia.notifier).state = 91;
    await t.pump();
    await assentar(t);

    expect(find.text('Ler a reflexão'), findsOneWidget);
    expect(gravados(await SharedPreferences.getInstance()),
        containsAll(['23', '91']));
  });

  testWidgets('trancada: o botão leva ao Salmo de hoje, já liberado',
      (t) async {
    final router = GoRouter(initialLocation: '/salmos/91', routes: [
      GoRoute(
        path: '/salmos/:numero',
        builder: (_, state) => LeituraSalmoScreen(
            numero: int.parse(state.pathParameters['numero']!)),
      ),
    ]);
    final c = ProviderContainer(overrides: [
      ...overridesPadrao(),
      salmoDoDialProvider.overrideWith(
          (_) => SalmosFixture.repo.getSalmoPorNumero(23)),
    ]);
    addTearDown(c.dispose);
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 6000);
    addTearDown(t.view.reset);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await assentar(t);

    expect(find.textContaining('amanhã'), findsNothing,
        reason: 'não dá para prometer quando este Salmo volta');
    expect(find.text('Explorar coleções'), findsNothing,
        reason: 'as coleções também estão trancadas');
    final botao = find.widgetWithText(TextButton, 'Ler o Salmo de hoje');
    expect(t.getSize(botao).height, greaterThanOrEqualTo(48));

    await t.tap(botao);
    await assentar(t);

    expect(find.textContaining('Salmo 23', findRichText: true), findsWidgets);
    expect(find.text('Ler a reflexão'), findsOneWidget);
    expect(trancada, findsNothing);
  });

  testWidgets('entrar por outra aba, sem Home nem leitura, já grava',
      (t) async {
    final router = GoRouter(initialLocation: '/x', routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/x', builder: (_, __) => const SizedBox()),
          ]),
          for (final p in ['/a', '/b', '/c'])
            StatefulShellBranch(routes: [
              GoRoute(path: p, builder: (_, __) => const SizedBox()),
            ]),
        ],
      ),
    ]);
    final c = ProviderContainer(overrides: [
      diaEspecialProvider.overrideWithValue(null), // 24/12 real não pode mudar o teste
      salmosRepositoryProvider.overrideWithValue(SalmosFixture.repo),
      salmoDoDialProvider.overrideWith(
          (_) => SalmosFixture.repo.getSalmoPorNumero(23)),
    ]);
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await assentar(t);

    expect(gravados(await SharedPreferences.getInstance()), ['23']);
  });
}
