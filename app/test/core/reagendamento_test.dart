import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/notifications/agendador.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/data/models/salmo.dart';
import 'package:salmos_app/data/repositories/salmos_repository.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';

import '../a11y/text_scale_harness.dart';

class _Notificacao extends NotificationService {
  final registro = <String>[];
  final manteve = <bool>[];
  var falharNaProxima = false;
  var permitido = true;

  @override
  Future<bool> avisosLiberados() async => permitido;

  @override
  Future<void> agendarJanela({
    required int hour,
    required int minute,
    required List<ItemAgenda> agenda,
    bool manterAtrasado = false,
  }) async {
    registro.add('começo $hour');
    manteve.add(manterAtrasado);
    if (falharNaProxima) {
      falharNaProxima = false;
      throw StateError('plugin');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    registro.add('fim $hour');
  }

  @override
  Future<void> cancelarJanela() async => registro.add('desligado');
}

class _RepositorioContado extends SalmosRepository {
  var leituras = 0;

  @override
  Future<List<Salmo>> getSalmos() {
    leituras++;
    return SalmosFixture.repo.getSalmos();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Notificacao notificacao;
  late SharedPreferences prefs;

  setUpAll(SalmosFixture.aquecer);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefNotificationEnabled: true,
      AppConstants.prefNotificationHour: 7,
    });
    prefs = await SharedPreferences.getInstance();
    NotificationService.instance = notificacao = _Notificacao();
    AgendadorSalmoDiario.reiniciar();
  });

  tearDown(() => NotificationService.instance = NotificationService());

  /// Abertura, Ajustes e onboarding: agendam sempre.
  Future<void> abrir() async => AgendadorSalmoDiario.reagendar(
        await SalmosFixture.repo.getSalmos(),
        colecoes: await SalmosFixture.repo.getColecoes(),
      );

  /// Volta ao app e toque no aviso: só se algo mudou.
  Future<void> voltar([SalmosRepository? repo]) =>
      AgendadorSalmoDiario.reagendarSeMudou(repo ?? SalmosFixture.repo);

  Future<void> depoisDeAberto() async {
    await abrir();
    notificacao.registro.clear();
    notificacao.manteve.clear();
  }

  const umaVez = ['começo 7', 'fim 7'];

  test('abertura agenda sempre, mesmo sem nada ter mudado', () async {
    await abrir();
    await abrir();

    expect(notificacao.registro, [...umaVez, ...umaVez]);
    expect(notificacao.manteve, [false, true]);
  });

  test('volta sem mudança não toca na agenda nem relê o catálogo', () async {
    await depoisDeAberto();
    final repo = _RepositorioContado();

    await voltar(repo);

    expect(notificacao.registro, isEmpty);
    expect(repo.leituras, 0);
  });

  test('volta antes de a splash agendar não faz nada: ela já vai agendar',
      () async {
    await voltar();
    expect(notificacao.registro, isEmpty);
  });

  final mudancas = <String, (Future<void> Function(), bool)>{
    'horário': (
      () => prefs.setInt(AppConstants.prefNotificationHour, 21),
      false,
    ),
    'sentimento': (
      () => prefs.setString(AppConstants.prefEmocaoInicial, 'luto'),
      false,
    ),
    'dia': (
      () async {
        final hoje = diaCivil(DateTime.now());
        const chave = AgendadorSalmoDiario.prefAssinatura;
        await prefs.setString(chave,
            prefs.getString(chave)!.replaceFirst('|$hoje|', '|${hoje - 1}|'));
      },
      true,
    ),
    'permissão recém concedida': (
      () async => notificacao.permitido = false,
      true,
    ),
  };

  for (final m in mudancas.entries) {
    test('volta reagenda quando muda: ${m.key}', () async {
      await depoisDeAberto();
      await m.value.$1();

      await voltar();

      expect(notificacao.registro, hasLength(2));
      expect(notificacao.manteve, [m.value.$2],
          reason: 'só horário e sentimento invalidam o aviso atrasado');
    });
  }

  test('toque no aviso e retomada juntos: uma execução só', () async {
    await depoisDeAberto();
    await prefs.setInt(AppConstants.prefNotificationHour, 21);

    await Future.wait([voltar(), voltar()]);

    expect(notificacao.registro, ['começo 21', 'fim 21']);
  });

  test('pedidos simultâneos entram em fila e o último vê o horário novo',
      () async {
    final primeiro = abrir();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await prefs.setInt(AppConstants.prefNotificationHour, 21);
    final segundo = abrir();
    await Future.wait([primeiro, segundo]);

    expect(notificacao.registro, ['começo 7', 'fim 7', 'começo 21', 'fim 21'],
        reason: 'dois agendamentos intercalados se atropelam');
  });

  test('falha de um não trava o próximo, e a volta tenta de novo', () async {
    notificacao.falharNaProxima = true;
    await expectLater(abrir(), throwsStateError);

    await voltar();

    expect(notificacao.registro, ['começo 7', 'começo 7', 'fim 7']);
  });

  testWidgets('voltar ao app reagenda quando mudou', (t) async {
    await t.runAsync(depoisDeAberto);
    await prefs.setInt(AppConstants.prefNotificationHour, 21);
    final ouvinte = AgendadorSalmoDiario.ouvirRetomada(SalmosFixture.repo);
    addTearDown(ouvinte.dispose);
    for (final estado in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      t.binding.handleAppLifecycleStateChanged(estado);
    }
    expect(notificacao.registro, isEmpty);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(milliseconds: 100));

    expect(notificacao.registro, ['começo 21', 'fim 21']);
  });
}
