import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/constants/app_constants.dart';
import '../../features/ebook/ebook_parser.dart';

/// Progresso de leitura de um e-book.
typedef EbookProgresso = ({bool aberto, Set<int> diasLidos});

class EbookProgressoNotifier
    extends FamilyAsyncNotifier<EbookProgresso, String> {
  @override
  Future<EbookProgresso> build(String id) async {
    final prefs = await SharedPreferences.getInstance();
    return (
      aberto: prefs.getBool(AppConstants.prefEbookAberto(id)) ?? false,
      diasLidos:
          (prefs.getStringList(AppConstants.prefEbookDiasLidos(id)) ?? [])
              .map(int.parse)
              .toSet(),
    );
  }

  // Nos dois: lê `state` depois do await e grava o state antes do disco. O
  // leitor chama marcarDiaLido a cada quadro de rolagem no fim da página; assim
  // o dia grava e loga uma vez só, e um método não desfaz o outro.
  Future<void> marcarAberto() async {
    await future;
    final atual = state.requireValue;
    if (atual.aberto) return;
    state = AsyncData((aberto: true, diasLidos: atual.diasLidos));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefEbookAberto(arg), true);
  }

  Future<void> marcarDiaLido(int dia) async {
    await future;
    final atual = state.requireValue;
    if (atual.diasLidos.contains(dia)) return;
    final lidos = {...atual.diasLidos, dia};
    state = AsyncData((aberto: atual.aberto, diasLidos: lidos));
    AnalyticsService.instance.logEbookDayRead(arg, dia, lidos.length);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        AppConstants.prefEbookDiasLidos(arg), [for (final d in lidos) '$d']);
  }
}

final ebookProgressoProvider = AsyncNotifierProvider.family<
    EbookProgressoNotifier, EbookProgresso, String>(EbookProgressoNotifier.new);

/// Páginas do e-book, lidas do asset.
final ebookPaginasProvider = FutureProvider.family<List<List<Bloco>>, String>(
    (ref, asset) async =>
        paginas(parseEbook(await rootBundle.loadString(asset))));

enum EstadoEbook { bloqueado, progresso, novo, liberado, lido }

/// Estado do card da Home. [sequencia] é a efetiva (`sequenciaEfetiva`).
EstadoEbook estadoEbook({
  required int sequencia,
  required bool liberado,
  required EbookProgresso progresso,
  int totalDias = 7,
}) {
  if (!liberado) {
    return sequencia == 0 ? EstadoEbook.bloqueado : EstadoEbook.progresso;
  }
  if (!progresso.aberto) return EstadoEbook.novo;
  return progresso.diasLidos.length >= totalDias
      ? EstadoEbook.lido
      : EstadoEbook.liberado;
}

/// Primeiro dia ainda não lido (1 se nenhum; 1 também se todos).
int proximoDia(Set<int> lidos, {int totalDias = 7}) {
  for (var d = 1; d <= totalDias; d++) {
    if (!lidos.contains(d)) return d;
  }
  return 1;
}

/// `ebook_progress_view`, no máximo uma vez por dia civil por estado.
Future<void> registrarVisaoEbook(
    String id, EstadoEbook estado, int sequencia, int hoje) async {
  final prefs = await SharedPreferences.getInstance();
  final chave = '$hoje:${estado.name}';
  if (prefs.getString(AppConstants.prefEbookVisto) == chave) return;
  await prefs.setString(AppConstants.prefEbookVisto, chave);
  AnalyticsService.instance.logEbookProgressView(id, estado.name, sequencia);
}
