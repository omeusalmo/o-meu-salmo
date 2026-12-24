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

  test('eventos do e-book chegam como texto', () async {
    await servico.logEbookProgressView('e1', 'progresso', 3);
    await servico.logEbookUnlocked('e1', 7, 'jornada');
    await servico.logEbookOpened('e1', 'card_novo', primeira: true);
    await servico.logEbookDayRead('e1', 2, 2);

    expect(ga.eventos['ebook_progress_view'],
        {'ebook_id': 'e1', 'state': 'progresso', 'streak_days': '3'});
    expect(ga.eventos['ebook_unlocked'],
        {'ebook_id': 'e1', 'streak_days': '7', 'source': 'jornada'});
    expect(ga.eventos['ebook_opened'],
        {'ebook_id': 'e1', 'source': 'card_novo', 'first_open': 'true'});
    expect(ga.eventos['ebook_day_read'],
        {'ebook_id': 'e1', 'day': '2', 'days_read_total': '2'});
  });
}
