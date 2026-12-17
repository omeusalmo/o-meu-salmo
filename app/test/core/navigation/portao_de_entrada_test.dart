import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/navigation/app_router.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/core/theme/app_theme.dart';

import '../../a11y/text_scale_harness.dart';
import '../../shared/fake_compra.dart';

class _Notificacao extends NotificationService {
  @override
  Future<bool> avisosLiberados() async => true;

  String? rotaDoAviso;

  @override
  String? consumirRotaPendente() {
    final r = rotaDoAviso;
    rotaDoAviso = null;
    return r;
  }

  @override
  Future<void> agendarJanela({
    required int hour,
    required int minute,
    required List<ItemAgenda> agenda,
    bool manterAtrasado = false,
  }) async {}

  @override
  Future<void> cancelarJanela() async {}
}

/// Link externo substituía o initialLocation '/splash' e pulava onboarding,
/// reagendamento e início de sessão.
///
/// Usa o appRouter de produção. O primeiro teste simula a abertura a frio pelo
/// link, e precisa rodar antes de qualquer outro toque no router.
void main() {
  late _Notificacao notificacao;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() {
    NotificationService.instance = notificacao = _Notificacao();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('omeusalmo/widget'), (_) async => null);
    reiniciarPortao();
    ligarLojaFalsa();
  });

  tearDown(() {
    NotificationService.instance = NotificationService();
    desligarLojaFalsa();
  });

  String local() => appRouter.routerDelegate.currentConfiguration.uri.path;

  Future<void> subir(WidgetTester t) async {
    await t.pumpWidget(ProviderScope(
      overrides: overridesPadrao(),
      child: MaterialApp.router(
        theme: AppTheme.darkTheme,
        routerConfig: appRouter,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ));
    await t.pump();
    await t.pump();
  }

  Future<void> passarSplash(WidgetTester t) async {
    await t.pump(const Duration(seconds: 3));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  void prefs({required bool onboardingFeito}) =>
      SharedPreferences.setMockInitialValues(
          {AppConstants.prefOnboardingDone: onboardingFeito});

  testWidgets('abertura a frio pelo link passa pela splash e chega ao destino',
      (t) async {
    prefs(onboardingFeito: true);
    t.binding.platformDispatcher.defaultRouteNameTestValue =
        'omeusalmo:///salmos/23';
    addTearDown(t.binding.platformDispatcher.clearDefaultRouteNameTestValue);

    await subir(t);
    expect(local(), '/splash');

    await passarSplash(t);
    expect(local(), '/salmos/23');
  });

  Future<void> abrirPeloLink(WidgetTester t, String link) async {
    appRouter.go('/splash');
    await subir(t);
    appRouter.go(link);
    await t.pump();
    await t.pump();
    expect(local(), '/splash', reason: 'o link não pode pular a splash');
    await passarSplash(t);
  }

  testWidgets('App Link https preserva o destino', (t) async {
    prefs(onboardingFeito: true);
    await abrirPeloLink(t, 'https://omeusalmo.com.br/salmos/91');
    expect(local(), '/salmos/91');
  });

  testWidgets('App Link do "Enviar para alguém" (com UTM) abre o salmo',
      (t) async {
    prefs(onboardingFeito: true);
    await abrirPeloLink(t, AppConstants.urlDoSalmoCompartilhado(27));
    expect(local(), '/salmos/27');
  });

  testWidgets('sem onboarding, o link leva ao onboarding', (t) async {
    prefs(onboardingFeito: false);
    await abrirPeloLink(t, 'omeusalmo:///salmos/23');
    expect(local(), '/onboarding');

    // Com o app vivo, no meio do onboarding, um segundo link também não pula.
    appRouter.go('omeusalmo:///salmos/91');
    await passarSplash(t);
    expect(local(), '/onboarding');
  });

  testWidgets('toque no aviso vence o link pendente, que não volta depois',
      (t) async {
    prefs(onboardingFeito: true);
    notificacao.rotaDoAviso = '/salmos/8';
    await abrirPeloLink(t, 'omeusalmo:///salmos/23');
    expect(local(), '/salmos/8');

    reiniciarPortao();
    appRouter.go('/splash');
    await t.pump();
    await t.pump();
    await passarSplash(t);
    expect(local(), '/home');
  });

  testWidgets('app já aberto: link vai direto', (t) async {
    prefs(onboardingFeito: true);
    appRouter.go('/splash');
    await subir(t);
    await passarSplash(t);
    expect(local(), '/home');

    appRouter.go('omeusalmo:///salmos/23');
    await passarSplash(t);
    expect(local(), '/salmos/23');
  });

  testWidgets('link sem caminho cai na Home, não na tela de erro', (t) async {
    prefs(onboardingFeito: true);
    await abrirPeloLink(t, 'omeusalmo:///');
    expect(local(), '/home');
  });
}
