import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/features/onboarding/onboarding_screen.dart';

import '../../a11y/text_scale_harness.dart';

class _Notificacao extends NotificationService {
  @override
  Future<bool> avisosLiberados() async => true;

  var concede = true;
  final agendados = <(int, int)>[];

  @override
  Future<bool> requestPermission() async => concede;

  @override
  Future<void> agendarJanela({
    required int hour,
    required int minute,
    required List<ItemAgenda> agenda,
    bool manterAtrasado = false,
  }) async =>
      agendados.add((hour, minute));

  @override
  Future<void> cancelarJanela() async {}
}

void main() {
  late _Notificacao notificacao;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NotificationService.instance = notificacao = _Notificacao();
  });

  tearDown(() => NotificationService.instance = NotificationService());

  Future<void> assentar(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> irParaPagina(WidgetTester t, int pagina) async {
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(pagina);
    await assentar(t);
  }

  Future<void> abrirNaTelaDoAviso(WidgetTester t) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 1000);
    addTearDown(t.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/home', builder: (_, __) => const Text('home')),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: overridesPadrao(),
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('pt', 'BR')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
    ));
    await irParaPagina(t, 3);
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.tap(find.text(texto));
    await assentar(t);
  }

  Future<SharedPreferences> concluir(WidgetTester t, String botao) async {
    await tocar(t, botao);
    await tocar(t, 'Prefiro não');
    expect(find.text('home'), findsOneWidget);
    return SharedPreferences.getInstance();
  }

  testWidgets('vem marcado em 07:00 e é esse o horário agendado', (t) async {
    await abrirNaTelaDoAviso(t);

    expect(
      t.getSemantics(find.text('Ao acordar · 07:00')),
      isSemantics(isSelected: true, isButton: true),
    );
    final p = await concluir(t, 'Quero receber');

    expect(p.getBool(AppConstants.prefNotificationEnabled), isTrue);
    expect(p.getInt(AppConstants.prefNotificationHour), 7);
    expect(p.getInt(AppConstants.prefNotificationMinute), 0);
    expect(notificacao.agendados, [(7, 0)]);
  });

  testWidgets('atalho de rotina é gravado antes de agendar', (t) async {
    await abrirNaTelaDoAviso(t);
    await tocar(t, 'Antes de dormir · 21:00');
    final p = await concluir(t, 'Quero receber');

    expect(p.getInt(AppConstants.prefNotificationHour), 21);
    expect(notificacao.agendados, [(21, 0)]);
  });

  testWidgets('outro horário usa o seletor e vale na agenda', (t) async {
    await abrirNaTelaDoAviso(t);
    await tocar(t, 'Outro horário');
    expect(find.text('Horário do Salmo do dia'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);

    Navigator.of(t.element(find.byType(TimePickerDialog)))
        .pop(const TimeOfDay(hour: 15, minute: 40));
    await assentar(t);

    expect(find.text('Outro horário · 15:40'), findsOneWidget);
    final p = await concluir(t, 'Quero receber');
    expect(p.getInt(AppConstants.prefNotificationMinute), 40);
    expect(notificacao.agendados, [(15, 40)]);
  });

  testWidgets('permissão negada: desligado, mas o horário fica guardado',
      (t) async {
    notificacao.concede = false;
    await abrirNaTelaDoAviso(t);
    await tocar(t, 'No almoço · 12:00');
    final p = await concluir(t, 'Quero receber');

    expect(p.getBool(AppConstants.prefNotificationEnabled), isFalse);
    expect(p.getInt(AppConstants.prefNotificationHour), 12);
    expect(notificacao.agendados, isEmpty);
  });

  testWidgets('"Agora não" não grava horário nenhum', (t) async {
    await abrirNaTelaDoAviso(t);
    final p = await concluir(t, 'Agora não');

    expect(p.getInt(AppConstants.prefNotificationHour), isNull);
    expect(p.getBool(AppConstants.prefNotificationEnabled), isNull);
  });

  testWidgets('em 2.0x num aparelho pequeno: rola e todo alvo tem 48dp',
      (t) async {
    await abrirNaTelaDoAviso(t);
    t.view.physicalSize = const Size(320, 640);
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await assentar(t);

    for (final texto in [
      'Ao acordar · 07:00',
      'Outro horário',
      'Quero receber',
      'Agora não',
    ]) {
      final alvo = find
          .ancestor(of: find.text(texto), matching: find.byType(InkWell))
          .first;
      await t.ensureVisible(alvo);
      await assentar(t);
      expect(t.getSize(alvo).height, greaterThanOrEqualTo(48), reason: texto);
      expect(alvo.hitTestable(), findsOneWidget, reason: texto);
    }
    for (final voltarOuPular in [
      find.byIcon(Icons.arrow_back_rounded),
      find.text('Pular'),
    ]) {
      final alvo = find
          .ancestor(of: voltarOuPular, matching: find.byType(GestureDetector))
          .first;
      expect(t.getSize(alvo).height, greaterThanOrEqualTo(48));
      expect(t.getSize(alvo).width, greaterThanOrEqualTo(48));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('com barra de status, o título não encosta em Voltar nem Pular',
      (t) async {
    await abrirNaTelaDoAviso(t);
    t.view.padding = const FakeViewPadding(top: 60, bottom: 24);
    await assentar(t);

    final pular = t.getRect(find
        .ancestor(
            of: find.text('Pular'), matching: find.byType(GestureDetector))
        .first);
    expect(t.getRect(find.text('Um Salmo por dia')).top,
        greaterThanOrEqualTo(pular.bottom));
  });
}
