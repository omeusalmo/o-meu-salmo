import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/notifications/agendador.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../a11y/text_scale_harness.dart';

/// Tocar hoje no aviso de ontem abre a reflexão daquele salmo. Só pelo aviso.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canal = MethodChannel('dexterous.com/flutter/local_notifications');
  final mensageiro =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final hoje = diaCivil(DateTime.now());

  /// Id de um aviso desta versão, [atras] dias atrás.
  int idDe(int atras) => NotificationService.idDoDia(hoje - atras);

  /// A 1.0.8 numerava pela posição na janela: o id não diz o dia.
  const idDa108 = 1001;

  late ProviderContainer c;
  late NotificationService servico;
  late int deHoje;
  late int deOntem;
  late int outro;
  Map<String, Object?>? abertura;
  Future<void>? liberacao;

  Map<String, Object?> toque(int id, int numero) => {
        'notificationId': id,
        'payload': '/salmos/$numero',
        'notificationResponseType': 0,
      };

  setUpAll(SalmosFixture.aquecer);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefUserSeed: 42,
      AppConstants.prefInstallDay: hoje - 10,
    });
    final agenda = await AgendadorSalmoDiario.montarAgenda(
      salmos: await SalmosFixture.repo.getSalmos(),
      prefs: await SharedPreferences.getInstance(),
    );
    deHoje = agenda.first.numero;
    deOntem = salmoDoDia(
      salmos: await SalmosFixture.repo.getSalmos(),
      semente: 42,
      installDay: hoje - 10,
      dia: hoje - 1,
    ).numero;
    outro = List.generate(150, (i) => i + 1)
        .firstWhere((n) => n != deHoje && n != deOntem);

    abertura = null;
    liberacao = null;
    mensageiro.setMockMethodCallHandler(canal, (m) async {
      if (m.method == 'getNotificationAppLaunchDetails') {
        return {
          'notificationLaunchedApp': abertura != null,
          if (abertura != null) 'notificationResponse': abertura,
        };
      }
      return m.method == 'initialize' ? true : null;
    });

    c = ProviderContainer(overrides: overridesPadrao());
    addTearDown(c.dispose);
    // A mesma ligação do main.dart.
    servico = NotificationService()
      ..aoAbrirPorNotificacao = (rota, id) {
        liberacao = liberarPeloAviso(c, int.parse(rota.split('/').last), id);
      };
  });

  Future<Set<int>> liberados() async {
    await liberacao;
    return c.read(unlockedPsalmsProvider.future);
  }

  Future<List<String>> gravados() async =>
      (await SharedPreferences.getInstance())
          .getStringList(AppConstants.prefUnlockedPsalms) ??
      [];

  Future<void> tocarComAppVivo(int id, int numero) =>
      mensageiro.handlePlatformMessage(
        canal.name,
        canal.codec.encodeMethodCall(
            MethodCall('didReceiveNotificationResponse', toque(id, numero))),
        (_) {},
      );

  test('app morto: o aviso de ontem libera o salmo, de forma permanente',
      () async {
    abertura = toque(idDe(1), deOntem);
    await servico.init();

    expect(servico.consumirRotaPendente(), '/salmos/$deOntem');

    expect(await liberados(), {deHoje, deOntem});
    expect(await gravados(), contains('$deOntem'));
  });

  test('app vivo: libera com o set já carregado e navega uma vez', () async {
    final rotas = <String>[];
    servico.onSelecionarRota = rotas.add;
    await servico.init();
    c.listen(unlockedPsalmsProvider, (_, __) {});
    expect(await c.read(unlockedPsalmsProvider.future), {deHoje});

    await tocarComAppVivo(idDe(1), deOntem);

    expect(await liberados(), {deHoje, deOntem});
    expect(rotas, ['/salmos/$deOntem']);
  });

  test('toque antes de o app ligar a navegação: a splash consome e libera',
      () async {
    await servico.init();
    await tocarComAppVivo(idDe(1), deOntem);
    expect(liberacao, isNull);

    servico.consumirRotaPendente();

    expect(await liberados(), contains(deOntem));
  });

  test('toque com o set ainda carregando não perde nenhum dos dois', () async {
    c.listen(unlockedPsalmsProvider, (_, __) {});
    liberacao = liberarPeloAviso(c, deOntem, idDe(1));

    expect(await liberados(), {deHoje, deOntem});
    expect(await gravados(), unorderedEquals(['$deHoje', '$deOntem']));
  });

  test('vale o que o aviso anunciou, mesmo com a emoção trocada depois',
      () async {
    // [outro] faz as vezes do salmo da emoção anterior.
    await liberarPeloAviso(c, outro, idDe(1));

    expect(await c.read(unlockedPsalmsProvider.future), contains(outro));
  });

  for (final atras in [2, 7, 13]) {
    test('aviso de $atras dias atrás não libera', () async {
      await liberarPeloAviso(c, outro, idDe(atras));

      expect(await c.read(unlockedPsalmsProvider.future), {deHoje});
    });
  }

  test('aviso da 1.0.8: libera quando o salmo é o de ontem', () async {
    abertura = toque(idDa108, deOntem);
    await servico.init();
    servico.consumirRotaPendente();

    expect(await liberados(), {deHoje, deOntem});
  });

  test('aviso da 1.0.8 com outro salmo não libera', () async {
    await liberarPeloAviso(c, outro, idDa108);

    expect(await c.read(unlockedPsalmsProvider.future), {deHoje});
  });
}
