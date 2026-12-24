import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/analytics/analytics_service.dart';
import 'package:salmos_app/core/apoio/apoio_service.dart';
import 'package:salmos_app/core/apoio/elegibilidade.dart';
import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/apoio/compra_service.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';
import 'package:salmos_app/data/providers/ebook_provider.dart';
import 'package:salmos_app/data/providers/jornada_provider.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';

import '../../a11y/text_scale_harness.dart';

class _DiaFalso extends DiaCivilNotifier {
  static int dia = 0;
  @override
  int build() => dia;
  @override
  int sincronizar() => dia;
}

class _Ga extends Fake implements FirebaseAnalytics {
  final nomes = <String>[];
  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    AnalyticsCallOptions? callOptions,
  }) async =>
      nomes.add(name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(SalmosFixture.aquecer);
  setUp(() => ApoioService.instance = ApoioService());

  ProviderContainer container() {
    final c = ProviderContainer(overrides: [
      salmosRepositoryProvider.overrideWithValue(SalmosFixture.repo),
      diaCivilProvider.overrideWith(_DiaFalso.new),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('Entitlements', () {
    test('liberar persiste e é idempotente', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      final n = c.read(entitlementsProvider.notifier);
      expect(await n.liberar('x'), isTrue);
      expect(await n.liberar('x'), isFalse);

      // Outro container = outra abertura do app, lendo do disco.
      final c2 = container();
      expect(await c2.read(entitlementsProvider.future), {'x'});
    });
  });

  group('Liberação pela Jornada', () {
    Future<ProviderContainer> noDia(
        DateTime d, Map<String, Object> prefs) async {
      _DiaFalso.dia = diaCivil(d);
      SharedPreferences.setMockInitialValues({
        AppConstants.prefUserSeed: 20260816,
        AppConstants.prefInstallDay: _DiaFalso.dia - 30,
        ...prefs,
      });
      return container();
    }

    final dia = DateTime(2026, 12, 10);

    test('sétimo dia seguido libera na hora, e suprime o pedido', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 1,
        AppConstants.prefJornadaDias: 6,
      });
      final hoje = (await c.read(salmoDoDialProvider.future))!.numero;
      await c.read(jornadaProvider.notifier).registrarLeitura(hoje);

      // 7 dias liberam o 02, e só o 02: o 01 pede 14.
      final lib = await c.read(entitlementsProvider.future);
      expect(lib, contains(ebookManhasId));
      expect(lib, isNot(contains(ebookGratisId)));
      expect(ApoioService.instance.ebookRecemLiberado, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(AppConstants.prefEntitlements),
          contains(ebookManhasId));
    });

    test('sequência quebrada não libera, mesmo com dias cru alto', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 2,
        AppConstants.prefJornadaDias: 9,
      });
      final hoje = (await c.read(salmoDoDialProvider.future))!.numero;
      await c.read(jornadaProvider.notifier).registrarLeitura(hoje);

      expect((await c.read(jornadaProvider.future)).dias, 1);
      expect(await c.read(entitlementsProvider.future), isEmpty);
      expect(ApoioService.instance.ebookRecemLiberado, isFalse);
    });

    test('migração: 7+ vivos libera o 02 na primeira abertura', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 1,
        AppConstants.prefJornadaDias: 12,
      });
      await c.read(jornadaProvider.future);
      final lib = await c.read(entitlementsProvider.future);
      expect(lib, contains(ebookManhasId));
      expect(lib, isNot(contains(ebookGratisId)));
    });

    test('migração: 14+ vivos libera os dois', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 1,
        AppConstants.prefJornadaDias: 15,
      });
      await c.read(jornadaProvider.future);
      expect(await c.read(entitlementsProvider.future),
          containsAll([ebookManhasId, ebookGratisId]));
    });

    test('quebrar a sequência depois não tira o 02', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 1,
        AppConstants.prefJornadaDias: 7,
        AppConstants.prefEntitlements: [ebookManhasId],
      });
      await c.read(jornadaProvider.future);
      expect(await c.read(entitlementsProvider.future),
          contains(ebookManhasId));
    });

    test('Luto abre sem entitlement, instalação limpa', () async {
      final c = await noDia(dia, {});
      expect(await c.read(entitlementsProvider.future), isEmpty);
      expect(ebookAberto(ebookPorId(ebookLutoId)!), isTrue);
      expect(ApoioService.instance.ebookRecemLiberado, isFalse);
    });

    test('apoiador antigo ganha 05 e 06, uma vez só', () async {
      final c = await noDia(dia, {AppConstants.prefApoiou: true});
      expect(await c.read(entitlementsProvider.future),
          containsAll(kEbooksDoApoio));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppConstants.prefEntitlementsMigracaoApoio), isTrue);
    });

    test('quem nunca apoiou não ganha nada pago', () async {
      final c = await noDia(dia, {});
      expect(await c.read(entitlementsProvider.future), isEmpty);
    });

    test('migração: 7+ stale não libera', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 3,
        AppConstants.prefJornadaDias: 12,
      });
      await c.read(jornadaProvider.future);
      expect(await c.read(entitlementsProvider.future), isEmpty);
    });

    test('já liberado e quebrou depois: continua liberado', () async {
      final c = await noDia(dia, {
        AppConstants.prefJornadaUltimoDia: diaCivil(dia) - 5,
        AppConstants.prefJornadaDias: 7,
        AppConstants.prefEntitlements: [ebookGratisId],
      });
      await c.read(jornadaProvider.future);
      expect(
          await c.read(entitlementsProvider.future), contains(ebookGratisId));
      expect(ApoioService.instance.ebookRecemLiberado, isFalse);
    });
  });

  test('dia da liberação: volta à Home não pede nada', () async {
    SharedPreferences.setMockInitialValues({});
    final apoio = ApoioService.instance..ebookRecemLiberado = true;
    await apoio.registrarLeitura(
        leituraConcluida: true, audioConcluido: false, sensivel: false);
    expect(apoio.temPendente, isTrue);
    expect(await apoio.aoVoltarParaHome(), Gatilho.nenhum);
    expect(apoio.temPendente, isFalse);
  });

  test('dia lido em rajada (quadros de rolagem): grava e loga uma vez',
      () async {
    SharedPreferences.setMockInitialValues({});
    final ga = _Ga();
    AnalyticsService.instance.analytics = ga;
    addTearDown(() => AnalyticsService.instance.analytics = null);
    final c = container();
    final n = c.read(ebookProgressoProvider(ebookGratisId).notifier);
    await c.read(ebookProgressoProvider(ebookGratisId).future);
    await Future.wait([for (var i = 0; i < 5; i++) n.marcarDiaLido(1)]);
    await n.marcarAberto();

    expect(ga.nomes.where((e) => e == 'ebook_day_read'), hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(AppConstants.prefEbookDiasLidos(ebookGratisId)),
        ['1'],
        reason: 'marcarAberto não pode desfazer o dia lido');
  });
}
