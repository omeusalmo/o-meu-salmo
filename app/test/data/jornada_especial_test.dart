import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/data/providers/jornada_provider.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';

import '../a11y/text_scale_harness.dart';

class _DiaFalso extends DiaCivilNotifier {
  static int dia = 0;
  @override
  int build() => dia;
  @override
  int sincronizar() => dia;
}

/// Jornada no dia especial: o salmo especial conta ao lado do pessoal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(SalmosFixture.aquecer);

  /// Roda no dia [d]; devolve (container, salmo pessoal).
  Future<(ProviderContainer, int)> dia(DateTime d) async {
    _DiaFalso.dia = diaCivil(d);
    SharedPreferences.setMockInitialValues({
      AppConstants.prefUserSeed: 20260816,
      AppConstants.prefInstallDay: _DiaFalso.dia,
    });
    final c = ProviderContainer(overrides: [
      salmosRepositoryProvider.overrideWithValue(SalmosFixture.repo),
      diaCivilProvider.overrideWith(_DiaFalso.new),
    ]);
    addTearDown(c.dispose);
    c.listen(salmoDoDialProvider, (_, __) {});
    final pessoal = (await c.read(salmoDoDialProvider.future))!.numero;
    expect(pessoal, isNot(96),
        reason: 'o teste precisa de pessoal != especial');
    return (c, pessoal);
  }

  Future<int> ler(ProviderContainer c, int n) async {
    await c.read(jornadaProvider.notifier).registrarLeitura(n);
    return (await c.read(jornadaProvider.future)).dias;
  }

  final natal = DateTime(2026, 12, 24);

  test('dia especial: ler o especial conta', () async {
    final (c, _) = await dia(natal);
    expect(await ler(c, 96), 1);
  });

  test('dia especial: ler o pessoal conta', () async {
    final (c, pessoal) = await dia(natal);
    expect(await ler(c, pessoal), 1);
  });

  test('dia especial: outro numero nao conta', () async {
    final (c, pessoal) = await dia(natal);
    final outro = [1, 2, 3].firstWhere((n) => n != pessoal);
    expect(await ler(c, outro), 0);
  });

  test('dia normal: ler o especial nao conta', () async {
    final (c, pessoal) = await dia(DateTime(2026, 12, 23));
    expect(await ler(c, 96), 0);
    expect(await ler(c, pessoal), 1, reason: 'o pessoal segue contando');
  });
}
