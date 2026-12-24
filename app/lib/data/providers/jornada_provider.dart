import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/apoio/apoio_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/ebooks_gate.dart';
import '../../core/entitlements/entitlements.dart';
import '../jornada.dart';
import 'salmos_providers.dart';

class JornadaNotifier extends AsyncNotifier<Jornada> {
  @override
  Future<Jornada> build() async {
    final prefs = await SharedPreferences.getInstance();
    final Jornada j = (
      ultimoDia: prefs.getInt(AppConstants.prefJornadaUltimoDia),
      dias: prefs.getInt(AppConstants.prefJornadaDias) ?? 0,
    );
    // Quem atualiza o app já com 7+ (02) ou 14+ (01) dias vivos ganha na abertura.
    await _talvezLiberarEbook(j, ref.read(diaCivilProvider), 'migracao');
    return j;
  }

  /// Grava cada e-book da escada (02 aos 7 dias, 01 aos 14) quando a sequência
  /// chega lá. Gravado, e não calculado depois: quebrar a sequência não tira.
  Future<void> _talvezLiberarEbook(Jornada j, int hoje, String origem) async {
    // Antes do toggle a contagem anda, mas nada é liberado: no primeiro dia
    // visível a migração concede o que a sequência já merece.
    if (!ebooksVisiveisAgora()) return;
    for (final e in escadaEbooks) {
      if (!liberaEbook(j, hoje, e.diasParaLiberar!)) continue;
      final bool agora;
      try {
        agora = await ref.read(entitlementsProvider.notifier).liberar(e.id);
      } catch (_) {
        // Disco falhou: a Jornada não pode cair junto. A migração tenta de novo
        // na próxima abertura.
        return;
      }
      if (!agora) continue;
      // Dia de agradecimento: nada de pedir apoio nem oferecer envio por cima.
      ApoioService.instance.ebookRecemLiberado = true;
      AnalyticsService.instance.logEbookUnlocked(e.id, j.dias, origem);
    }
  }

  /// Chamado pela leitura. Conta só se [numero] é o Salmo do dia de hoje, o
  /// mesmo que a Home e a notificação usam (`salmoDoDialProvider`), ou o salmo
  /// do dia especial, quando hoje é um.
  /// Devolve true se [numero] é um deles, tenha o dia contado agora ou antes.
  Future<bool> registrarLeitura(int numero) async {
    // Toque na notificação com o app vivo chega antes do onResume: acerta o
    // dia antes de comparar, senão compara com o salmo de ontem.
    final dia = ref.read(diaCivilProvider.notifier).sincronizar();
    final hoje = await ref.read(salmoDoDialProvider.future);
    final especial = ref.read(diaEspecialProvider)?.salmo;
    if (hoje?.numero != numero && especial != numero) return false;
    final atual = await future;
    final novo = registrarDia(atual, dia);
    if (novo == atual) return true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.prefJornadaUltimoDia, novo.ultimoDia!);
    await prefs.setInt(AppConstants.prefJornadaDias, novo.dias);
    // Entitlement antes do state: a Home nunca vê "7 de 7" sem o e-book.
    await _talvezLiberarEbook(novo, dia, 'jornada');
    state = AsyncData(novo);
    AnalyticsService.instance.logJornadaDia(novo.dias);
    return true;
  }
}

final jornadaProvider =
    AsyncNotifierProvider<JornadaNotifier, Jornada>(JornadaNotifier.new);
