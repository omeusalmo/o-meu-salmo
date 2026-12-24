import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/analytics/analytics_service.dart';
import 'package:salmos_app/core/apoio/apoio_service.dart';
import 'package:salmos_app/core/constants/copy_apoio.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/data/jornada.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:salmos_app/features/home/home_screen.dart';
import 'package:salmos_app/shared/widgets/apoio_card.dart';
import 'package:salmos_app/shared/widgets/breathing_circle.dart';

import '../../a11y/text_scale_harness.dart';
import '../../shared/fake_compra.dart';
import 'home_fixtures.dart';

class _GA extends Fake implements FirebaseAnalytics {
  final eventos = <(String, Map<String, Object>?)>[];

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    AnalyticsCallOptions? callOptions,
  }) async =>
      eventos.add((name, parameters));
}

const _chips = [
  'Ansiedade', 'Sono', 'Gratidão', 'Luto',
  'Esperança', 'Perdão', 'Louvor', 'Proteção',
];

/// Matriz de estados da Home: textos, semântica, alvos, escala e analytics.
void main() {
  final hoje = diaCivil(DateTime.now());
  late _GA ga;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApoioService.instance = ApoioService();
    ligarLojaFalsa();
    AnalyticsService.instance.analytics = ga = _GA();
  });

  tearDown(() {
    AnalyticsService.instance.analytics = null;
    desligarLojaFalsa();
  });

  Future<void> abrir(
    WidgetTester t, {
    Jornada? j,
    double escala = 1.0,
    Size tamanho = const Size(390, 1400),
    ThemeMode modo = ThemeMode.light,
  }) =>
      renderizar(t, const HomeScreen(),
          nome: 'home matriz',
          escala: escala,
          tamanho: tamanho,
          modo: modo,
          overrides: [
            ...overridesPadrao(),
            salmoFixo(),
            jornadaFalsa(j ?? (ultimoDia: hoje - 1, dias: 0)),
          ]);

  void alvoOk(WidgetTester t, String label) {
    final f = find.bySemanticsLabel(label);
    expect(f, findsOneWidget, reason: label);
    final s = t.getSize(f);
    expect(s.height, greaterThanOrEqualTo(48), reason: label);
    expect(s.width, greaterThanOrEqualTo(48), reason: label);
  }

  testWidgets('dia 1: Ler, sem contagem, sem apoio', (t) async {
    await abrir(t);
    expect(find.text('Ler o salmo'), findsOneWidget);
    expect(find.byType(ApoioCardHome), findsNothing);
  });

  testWidgets('lido com streak 5: Reler e contagem', (t) async {
    await abrir(t, j: (ultimoDia: hoje, dias: 5));
    expect(find.text('Reler o salmo'), findsOneWidget);
    expect(find.textContaining('5 dias seguidos', findRichText: true),
        findsOneWidget);
  });

  testWidgets('dia 8: card de apoio aparece e Dispensar some com ele',
      (t) async {
    SharedPreferences.setMockInitialValues(prefsDia8());
    ApoioService.instance = ApoioService();
    final h = t.ensureSemantics();
    await abrir(t);
    expect(find.byType(ApoioCardHome), findsOneWidget);
    alvoOk(t, CopyApoio.cardDispensar);
    await t.tap(find.bySemanticsLabel(CopyApoio.cardDispensar));
    await t.pump();
    await t.pump();
    expect(find.byType(ApoioCardHome), findsNothing);
    h.dispose();
  });

  for (final (modo, nome) in [
    (ThemeMode.light, 'claro'),
    (ThemeMode.dark, 'escuro'),
  ]) {
    testWidgets('semântica e alvos >= 48dp ($nome)', (t) async {
      SharedPreferences.setMockInitialValues(prefsDia8());
      ApoioService.instance = ApoioService();
      final h = t.ensureSemantics();
      await abrir(t, modo: modo);

      alvoOk(t, 'Ajustes');
      alvoOk(t, 'Respirar um minuto, com o Salmo 46');
      alvoOk(t, CopyApoio.cardDispensar);
      for (final c in _chips) {
        alvoOk(t, '$c. Abrir os Salmos para ${c.toLowerCase()}.');
      }
      expect(tester(t, find.text('Ler o salmo')).height,
          greaterThanOrEqualTo(56));
      final apoiar = find.ancestor(
          of: find.text(CopyApoio.cardCta), matching: find.byType(InkWell));
      expect(t.getSize(apoiar.first).height, greaterThanOrEqualTo(48));
      h.dispose();
    });
  }

  for (final w in [320.0, 390.0]) {
    testWidgets('fonte 2.0x sem overflow em ${w.toInt()}dp', (t) async {
      SharedPreferences.setMockInitialValues(prefsDia8());
      ApoioService.instance = ApoioService();
      final r = await renderizar(t, const HomeScreen(),
          nome: 'home 2x',
          escala: 2.0,
          tamanho: Size(w, 900),
          overrides: [
            ...overridesPadrao(),
            salmoFixo(),
            jornadaFalsa((ultimoDia: hoje, dias: 5)),
          ]);
      expect(r.achados, isEmpty);
    });
  }

  testWidgets('reduced motion: orbe parada', (t) async {
    await abrir(t);
    expect(t.binding.transientCallbackCount, 0);
  });

  // ── Analytics ──────────────────────────────────────────────────────────────

  Future<void> comRouter(WidgetTester t, Jornada j) async {
    SharedPreferences.setMockInitialValues(prefsDia8());
    ApoioService.instance = ApoioService();
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(390, 1800);
    addTearDown(t.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
      GoRoute(path: '/:x', builder: (_, __) => const SizedBox()),
      GoRoute(path: '/:x/:y', builder: (_, __) => const SizedBox()),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...overridesPadrao(),
        salmoFixo(),
        jornadaFalsa(j),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.darkTheme,
        builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Iterable<Map<String, Object>?> homeTaps() =>
      ga.eventos.where((e) => e.$1 == 'home_tap').map((e) => e.$2);

  testWidgets('home_tap ler', (t) async {
    await comRouter(t, (ultimoDia: hoje - 1, dias: 0));
    await t.tap(find.text('Ler o salmo'));
    expect(homeTaps(), [
      {'target': 'ler'}
    ]);
  });

  testWidgets('home_tap reler', (t) async {
    await comRouter(t, (ultimoDia: hoje, dias: 5));
    await t.tap(find.text('Reler o salmo'));
    expect(homeTaps(), [
      {'target': 'reler'}
    ]);
  });

  testWidgets('home_tap colecao com collection_id', (t) async {
    await comRouter(t, (ultimoDia: hoje - 1, dias: 0));
    await t.tap(find.text('Luto'));
    expect(homeTaps(), [
      {'target': 'colecao', 'collection_id': 'luto'}
    ]);
  });

  testWidgets('home_tap respirar', (t) async {
    await comRouter(t, (ultimoDia: hoje - 1, dias: 0));
    await t.tap(find.text('Respirar um minuto'));
    expect(homeTaps(), [
      {'target': 'respirar'}
    ]);
  });

  testWidgets('home_tap apoiar', (t) async {
    await comRouter(t, (ultimoDia: hoje - 1, dias: 0));
    await t.tap(find.text(CopyApoio.cardCta));
    expect(homeTaps(), [
      {'target': 'apoiar'}
    ]);
  });

  testWidgets('respirar_concluido ao fim do primeiro ciclo de 9s',
      (t) async {
    await t.pumpWidget(const MaterialApp(home: BreathingCircle()));
    await t.pump(const Duration(seconds: 8));
    expect(ga.eventos.where((e) => e.$1 == 'respirar_concluido'), isEmpty);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(ga.eventos.where((e) => e.$1 == 'respirar_concluido').length, 1);
    await t.pump(const Duration(seconds: 9));
    expect(ga.eventos.where((e) => e.$1 == 'respirar_concluido').length, 1);
    await t.pumpWidget(const SizedBox());
  });
}

Size tester(WidgetTester t, Finder f) => t.getSize(
    find.ancestor(of: f, matching: find.byType(ConstrainedBox)).first);
