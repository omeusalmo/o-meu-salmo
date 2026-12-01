import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/analytics/analytics_service.dart';

class _Falso extends Fake implements FirebaseAnalytics {
  final eventos = <String, Map<String, Object>?>{};

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    AnalyticsCallOptions? callOptions,
  }) async {
    eventos[name] = parameters;
  }
}

/// No GA4 booleano é descartado pelo SDK e número chegou vazio. Tudo vai como
/// texto.
void main() {
  late _Falso ga;
  final servico = AnalyticsService.instance;

  setUp(() => servico.analytics = ga = _Falso());
  tearDown(() => servico.analytics = null);

  test('booleano e número chegam como texto', () async {
    await servico.logOnboardingDone(
        emocao: 'paz', dadosDeUso: true, notificacao: false);
    await servico.logPsalmReadComplete(23, 40);

    expect(ga.eventos['onboarding_done'],
        {'emotion_id': 'paz', 'usage_data': 'true', 'notif_opt_in': 'false'});
    expect(ga.eventos['psalm_read_complete'],
        {'psalm_number': '23', 'seconds': '40'});
  });

  test('evento sem parâmetro continua sem parâmetro', () async {
    await servico.logSupportShare();
    expect(ga.eventos.containsKey('support_share'), isTrue);
    expect(ga.eventos['support_share'], isNull);
  });
}
