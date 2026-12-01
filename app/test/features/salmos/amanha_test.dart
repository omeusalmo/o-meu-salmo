import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/notifications/agendador.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:salmos_app/features/salmos/leitura_salmo_screen.dart';

import '../../a11y/text_scale_harness.dart';

class _Notificacao extends NotificationService {
  var liberados = true;

  @override
  Future<bool> avisosLiberados() async => liberados;
}

/// "Amanhã: Salmo X" no fim da leitura do Salmo do dia tem de anunciar o mesmo
/// salmo que o aviso e a Home vão mostrar. Providers reais, sem override do
/// Salmo do dia.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  late _Notificacao notificacao;

  setUp(() => NotificationService.instance = notificacao = _Notificacao());
  tearDown(() => NotificationService.instance = NotificationService());

  /// Emoção com alternância de coleção, dos dois lados do par/ímpar.
  Future<List<ItemAgenda>> preparar(int diasDeUso, {bool? aviso}) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefUserSeed: 4242,
      AppConstants.prefInstallDay: diaCivil(DateTime.now()) - diasDeUso,
      AppConstants.prefEmocaoInicial: 'luto',
      if (aviso != null) AppConstants.prefNotificationEnabled: aviso,
      AppConstants.prefNotificationHour: 7,
      AppConstants.prefNotificationMinute: 5,
    });
    return AgendadorSalmoDiario.montarAgenda(
      salmos: await SalmosFixture.repo.getSalmos(),
      colecoes: await SalmosFixture.repo.getColecoes(),
      prefs: await SharedPreferences.getInstance(),
    );
  }

  Future<void> ler(WidgetTester t, int numero, {double escala = 1.0}) =>
      renderizar(
        t,
        LeituraSalmoScreen(numero: numero),
        nome: 'amanhã',
        escala: escala,
        tamanho: escala > 1 ? kTelaPequena : const Size(360, 6000),
      );

  for (final diasDeUso in [6, 7]) {
    testWidgets('mesmo salmo de amanhã que o agendador (offset $diasDeUso)',
        (t) async {
      final agenda = await preparar(diasDeUso, aviso: true);
      await ler(t, agenda[0].numero);

      expect(find.text('Amanhã: Salmo ${agenda[1].numero} às 07:05'),
          findsOneWidget);
    });
  }

  testWidgets('aviso desligado: sem horário', (t) async {
    final agenda = await preparar(6, aviso: false);
    await ler(t, agenda[0].numero);

    expect(find.text('Amanhã: Salmo ${agenda[1].numero}'), findsOneWidget);
    expect(find.textContaining('às 07:05'), findsNothing);
  });

  testWidgets('aviso ligado no app mas bloqueado no Android: sem horário',
      (t) async {
    notificacao.liberados = false;
    final agenda = await preparar(6, aviso: true);
    await ler(t, agenda[0].numero);

    expect(find.text('Amanhã: Salmo ${agenda[1].numero}'), findsOneWidget);
    expect(find.textContaining('às 07:05'), findsNothing);
  });

  testWidgets('bloqueio feito nos ajustes do Android vale na volta ao app',
      (t) async {
    final agenda = await preparar(6, aviso: true);
    await ler(t, agenda[0].numero);
    expect(find.textContaining('às 07:05'), findsOneWidget);

    notificacao.liberados = false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    expect(find.textContaining('às 07:05'), findsNothing);
    expect(find.textContaining('Amanhã:'), findsOneWidget);
  });

  testWidgets('outro Salmo não anuncia amanhã', (t) async {
    final agenda = await preparar(6, aviso: true);
    await ler(t, agenda[1].numero);

    expect(find.textContaining('Amanhã:'), findsNothing);
  });

  testWidgets('2.0x em tela pequena não estoura', (t) async {
    final agenda = await preparar(6, aviso: true);
    await ler(t, agenda[0].numero, escala: 2.0);
    await t.scrollUntilVisible(find.textContaining('Amanhã:'), 300,
        scrollable: find.byType(Scrollable).first);

    expect(t.takeException(), isNull);
  });
}
