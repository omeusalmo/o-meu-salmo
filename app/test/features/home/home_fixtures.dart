import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/data/jornada.dart';
import 'package:salmos_app/data/providers/jornada_provider.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';

import '../../a11y/text_scale_harness.dart';

class FakeJornada extends JornadaNotifier {
  final Jornada j;
  FakeJornada(this.j);

  @override
  Future<Jornada> build() async => j;
}

Override jornadaFalsa(Jornada j) =>
    jornadaProvider.overrideWith(() => FakeJornada(j));

/// Salmo 23 sempre, para o teste não depender do dia nem da semente.
Override salmoFixo() => salmoDoDialProvider.overrideWith(
    (ref) async => (await SalmosFixture.repo.getSalmos())
        .firstWhere((s) => s.numero == 23));

/// Passou do sétimo dia, nunca apoiou nem dispensou: o card é devido.
Map<String, Object> prefsDia8() => {
      AppConstants.prefPrimeiraAberturaMs: DateTime.now()
          .subtract(const Duration(days: 30))
          .millisecondsSinceEpoch,
      AppConstants.prefLeiturasCompletas: 20,
      AppConstants.prefReviewSessionCount: 9,
      AppConstants.prefUserSeed: 20260816,
      AppConstants.prefNotificationEnabled: false,
    };
