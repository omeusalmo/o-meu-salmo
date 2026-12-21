import 'package:flutter/widgets.dart' show AppLifecycleListener, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/salmo.dart';
import '../dia_especial.dart';
import '../salmo_do_dia.dart';
import '../models/colecao.dart';
import 'onboarding_provider.dart';
import '../repositories/salmos_repository.dart';
import '../../core/constants/app_constants.dart';
import '../../core/notifications/notification_service.dart';

// Repositório como singleton gerenciado pelo Riverpod
final salmosRepositoryProvider = Provider<SalmosRepository>(
  (_) => SalmosRepository(),
);

final salmosProvider = FutureProvider<List<Salmo>>((ref) {
  return ref.read(salmosRepositoryProvider).getSalmos();
});

final colecoesProvider = FutureProvider<List<Colecao>>((ref) {
  return ref.read(salmosRepositoryProvider).getColecoes();
});

// .family permite buscar um salmo específico por número sem carregar tudo de novo
final salmoDetalheProvider = FutureProvider.family<Salmo?, int>((ref, numero) {
  return ref.read(salmosRepositoryProvider).getSalmoPorNumero(numero);
});

final colecaoDetalheProvider =
    FutureProvider.family<Colecao?, String>((ref, id) {
  return ref.read(salmosRepositoryProvider).getColecaoPorId(id);
});

/// Dia civil de hoje, como estado. Um FutureProvider que lesse DateTime.now()
/// guardaria o dia da abertura enquanto o processo vivesse: aberto às 22h e
/// retomado às 7h, a Home mostraria o salmo de ontem e a Jornada não contaria
/// a leitura de hoje. Atualiza ao voltar ao primeiro plano e quando alguém
/// chama [DiaCivilNotifier.sincronizar].
class DiaCivilNotifier extends Notifier<int> {
  @override
  int build() {
    final ouvinte = AppLifecycleListener(onResume: sincronizar);
    ref.onDispose(ouvinte.dispose);
    return diaCivil(DateTime.now());
  }

  /// Devolve o dia de agora; só notifica se virou.
  int sincronizar() {
    final agora = diaCivil(DateTime.now());
    if (agora != state) state = agora;
    return agora;
  }
}

final diaCivilProvider =
    NotifierProvider<DiaCivilNotifier, int>(DiaCivilNotifier.new);

/// Dia especial de hoje (ou null), derivado do dia civil: vira com ele.
/// `diaCivil` é dias desde a época em UTC, então voltar para data é UTC também.
final diaEspecialProvider = Provider<DiaEspecial?>((ref) => diaEspecialDe(
    DateTime.fromMillisecondsSinceEpoch(ref.watch(diaCivilProvider) * 86400000,
        isUtc: true)));

/// O salmo do dia especial, para a Home. Null fora dele.
final salmoEspecialProvider = FutureProvider<Salmo?>((ref) async {
  final e = ref.watch(diaEspecialProvider);
  return e == null ? null : ref.watch(salmoDetalheProvider(e.salmo).future);
});

// Retorna o Salmo do dia único por usuário — sem repetição por ciclo completo.
// Seed gerado uma vez no primeiro acesso; embaralhamento Fisher-Yates determinístico.
final salmoDoDialProvider =
    FutureProvider<Salmo?>((ref) => _salmoDaqui(ref, emDias: 0));

/// O de amanhã, pela mesma conta, para anunciar no fim da leitura de hoje.
final salmoDeAmanhaProvider =
    FutureProvider<Salmo?>((ref) => _salmoDaqui(ref, emDias: 1));

Future<Salmo?> _salmoDaqui(Ref ref, {required int emDias}) {
  // Só para recalcular quando a emoção mudar; o valor vem das prefs, porque o
  // provider começa em paz até o load assíncrono terminar.
  ref.watch(emocaoInicialProvider);
  final dia = ref.watch(diaCivilProvider) + emDias;
  return _salmoNoDia(ref.read(salmosRepositoryProvider), dia);
}

/// O salmo de um dia civil para este usuário, com a emoção de agora.
Future<Salmo?> _salmoNoDia(SalmosRepository repo, int dia) async {
  final todos = await repo.getSalmos();
  if (todos.isEmpty) return null;

  final prefs = await SharedPreferences.getInstance();
  final filtrados = salmosDaColecao(
    todos,
    await repo.getColecoes(),
    emocaoSalva(prefs).colecaoId,
  );

  final id = await identidadeDoUsuario(prefs);

  return salmoDoDiaComEmocao(
    todos: todos,
    filtrados: filtrados,
    semente: id.semente,
    installDay: id.installDay,
    dia: dia,
  ).salmo;
}

/// Salmos com a reflexão liberada: os que já foram Salmo do dia, mais o de
/// hoje. O de hoje entra aqui, então vale por qualquer caminho (Home,
/// notificação, widget, link), e quem lê o set já o recebe: não há quadro em
/// que ele apareça trancado. A única outra entrada é [liberarPeloAviso]. Os
/// outros salmos seguem trancados.
///
/// O MainShell mantém este provider ligado para a liberação ficar gravada mesmo
/// sem a pessoa abrir a leitura.
class UnlockedPsalmsNotifier extends AsyncNotifier<Set<int>> {
  @override
  Future<Set<int>> build() async {
    final salmoDeHoje = ref.watch(salmoDoDialProvider.future);
    // No dia especial o salmo dele vale como Salmo do dia.
    final especial = ref.watch(diaEspecialProvider)?.salmo;
    Salmo? hoje;
    try {
      hoje = await salmoDeHoje;
    } catch (_) {
      // Sem o de hoje, o que já estava liberado continua valendo.
    }
    final prefs = await SharedPreferences.getInstance();
    final liberados = _liberadosEm(prefs);
    final novos = {
      if (hoje != null) hoje.numero,
      if (especial != null) especial
    };
    if (!liberados.containsAll(novos)) {
      await _gravarLiberados(prefs, liberados..addAll(novos));
    }
    return liberados;
  }
}

final unlockedPsalmsProvider =
    AsyncNotifierProvider<UnlockedPsalmsNotifier, Set<int>>(
  UnlockedPsalmsNotifier.new,
);

Set<int> _liberadosEm(SharedPreferences prefs) =>
    (prefs.getStringList(AppConstants.prefUnlockedPsalms) ?? [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();

Future<void> _gravarLiberados(SharedPreferences prefs, Set<int> liberados) =>
    prefs.setStringList(
      AppConstants.prefUnlockedPsalms,
      liberados.map((n) => n.toString()).toList(),
    );

/// Toque hoje no aviso de ontem: libera para sempre o salmo que ele anunciou.
/// Só quem abre por notificação chama (ver main.dart).
///
/// O id do aviso diz o dia, então vale o número do payload, mesmo que a emoção
/// tenha mudado depois. Os avisos até a 1.0.8 não dizem o dia: aí o número tem
/// de ser o salmo de ontem pela conta de agora.
///
/// Fora do notifier de propósito: ler e gravar sem `await` no meio não perde
/// escrita para um build em andamento.
Future<void> liberarPeloAviso(
  ProviderContainer container,
  int numero,
  int? idDoAviso,
) async {
  try {
    final ontem = diaCivil(DateTime.now()) - 1;
    final deOntem = NotificationService.idEhDoDia(idDoAviso, ontem) ??
        (await _salmoNoDia(container.read(salmosRepositoryProvider), ontem))
                ?.numero ==
            numero;
    if (!deOntem) return;
    final prefs = await SharedPreferences.getInstance();
    final liberados = _liberadosEm(prefs);
    if (!liberados.add(numero)) return;
    await _gravarLiberados(prefs, liberados);
    container.invalidate(unlockedPsalmsProvider);
  } catch (e) {
    debugPrint('[Notif] liberação pelo aviso falhou: $e');
  }
}
