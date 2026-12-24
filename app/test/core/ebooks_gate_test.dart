import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/copy_apoio.dart';
import 'package:salmos_app/core/constants/copy_ebook.dart';
import 'package:salmos_app/core/ebooks_gate.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';
import 'package:salmos_app/core/navigation/app_router.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/features/ajustes/ajustes_screen.dart';
import 'package:salmos_app/features/home/home_screen.dart';

import '../a11y/text_scale_harness.dart';
import '../features/home/home_fixtures.dart';
import '../shared/fake_compra.dart';

void main() {
  final antes = DateTime(2027, 1, 3, 23, 59);
  final depois = DateTime(2027, 1, 4, 0, 1);
  final original = relogioEbooks;
  tearDown(() => relogioEbooks = original);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ligarLojaFalsa();
  });
  tearDown(desligarLojaFalsa);

  test('helper: vira no dia 04/01 local, não antes', () {
    expect(ebooksVisiveis(antes), isFalse);
    expect(ebooksVisiveis(DateTime(2026, 12, 24)), isFalse);
    expect(ebooksVisiveis(depois), isTrue);
    expect(ebooksVisiveis(DateTime(2027, 1, 4)), isTrue);
    expect(ebooksVisiveis(DateTime(2027, 6, 1)), isTrue);
  });

  test('copy do apoio: antes da data não menciona e-book', () {
    expect(CopyApoio.apoioNota(false), isNot(contains('e-book')));
    expect(CopyApoio.apoioNota(true), contains('e-books'));
  });

  group('Home', () {
    Future<void> abrir(WidgetTester t) => renderizar(t, const HomeScreen(),
        nome: 'gate home',
        escala: 1.0,
        tamanho: const Size(390, 1400),
        overrides: [
          ...overridesPadrao(),
          salmoFixo(),
          jornadaFalsa((ultimoDia: 0, dias: 3)),
        ]);

    testWidgets('antes: sem card nem link de e-books', (t) async {
      relogioEbooks = () => antes;
      await abrir(t);
      expect(find.text(CopyEbook.verTodos), findsNothing);
      expect(find.textContaining('Salmos para começar o dia'), findsNothing);
      expect(find.text('Como você está hoje?'), findsOneWidget);
    });

    testWidgets('depois: card e link, com 48dp no link', (t) async {
      relogioEbooks = () => depois;
      await abrir(t);
      expect(find.text(CopyEbook.verTodos), findsOneWidget);
      expect(find.textContaining('Salmos para começar o dia'), findsOneWidget);
      final h = t.getSize(find
          .ancestor(
              of: find.text(CopyEbook.verTodos),
              matching: find.byType(ConstrainedBox))
          .first)
          .height;
      expect(h, greaterThanOrEqualTo(48));
    });

    testWidgets('card ocupa a largura toda do conteúdo', (t) async {
      relogioEbooks = () => depois;
      await abrir(t);
      final card = t.getSize(find
          .ancestor(
              of: find.textContaining('Salmos para começar o dia'),
              matching: find.byType(AnimatedContainer))
          .first);
      // 390 - 2 x sp5 (20) de padding da folha.
      expect(card.width, 350);
    });
  });

  group('Ajustes', () {
    Future<void> abrir(WidgetTester t) => renderizar(t, const AjustesScreen(),
        nome: 'gate ajustes', escala: 1.0, tamanho: const Size(360, 2000));

    testWidgets('antes: sem a seção E-books', (t) async {
      relogioEbooks = () => antes;
      await abrir(t);
      expect(find.text('E-books'), findsNothing);
      expect(find.text(CopyEbook.restaurar), findsNothing);
    });

    testWidgets('depois: seção E-books presente', (t) async {
      relogioEbooks = () => depois;
      await abrir(t);
      expect(find.text('E-books'), findsOneWidget);
    });
  });

  group('Rotas', () {
    Future<void> subir(WidgetTester t) async {
      await t.pumpWidget(ProviderScope(
        overrides: overridesPadrao(),
        child: MaterialApp.router(
            theme: AppTheme.darkTheme, routerConfig: appRouter),
      ));
      await t.pump();
    }

    String local() => appRouter.routerDelegate.currentConfiguration.uri.path;

    testWidgets('antes: /ebooks e /ebook/:id caem na Home', (t) async {
      relogioEbooks = () => antes;
      reiniciarPortao();
      liberarEntrada();
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      await subir(t);
      appRouter.go('/ebooks');
      await t.pump();
      await t.pump();
      expect(local(), '/');
      appRouter.go('/ebook/$ebookLutoId');
      await t.pump();
      await t.pump();
      expect(local(), '/');
      await t.pump(const Duration(seconds: 5));
    });
  });
}
