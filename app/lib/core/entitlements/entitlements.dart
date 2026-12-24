import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics_service.dart';
import '../apoio/compra_service.dart' show kEbooksDoApoio;
import '../constants/app_constants.dart';

/// Um e-book do catálogo.
/// - [productId] nulo = grátis; senão é o id do produto não consumível da Play.
/// - [diasParaLiberar]: grátis pela Jornada = dias seguidos; 0 = aberto para
///   todos (Luto, sem recompensa, sem entitlement); nulo = pago.
typedef Ebook = ({
  String id,
  String titulo,
  String subtitulo,
  String asset,
  String capa,
  String? productId,
  int totalDias,
  int? diasParaLiberar,
});

const ebookGratisId = 'ebook_01_gratis';
const ebookManhasId = 'ebook_02_manhas';
const ebookLutoId = 'ebook_04_luto';

/// Catálogo.
///
/// ⚠️ Conteúdo pago (03, 05, 06) NÃO está no git (repo público): o script
/// `tools/copiar_ebooks_pagos.sh` copia para `assets/ebooks/` antes do build.
/// Quem extrair o APK lê; aceito a R$ 6,90.
const List<Ebook> catalogoEbooks = [
  (
    id: ebookGratisId,
    titulo: '7 dias de paz com os Salmos',
    subtitulo: 'Sete leituras curtas, de cinco a dez minutos.',
    asset: 'assets/ebooks/ebook_01_gratis.md',
    capa: 'assets/images/ebooks/ebook_01.jpg',
    productId: null,
    totalDias: 7,
    diasParaLiberar: 14,
  ),
  (
    id: ebookManhasId,
    titulo: 'Salmos para começar o dia',
    subtitulo: 'Cinco manhãs para começar com calma.',
    asset: 'assets/ebooks/ebook_02_manhas.md',
    capa: 'assets/images/ebooks/ebook_02.jpg',
    productId: null,
    totalDias: 5,
    diasParaLiberar: 7,
  ),
  (
    id: 'ebook_03_quaresma',
    titulo: 'Quaresma com os Salmos',
    subtitulo: '40 dias de oração, da Quarta-feira de Cinzas à Páscoa.',
    asset: 'assets/ebooks/ebook_03_quaresma.md',
    capa: 'assets/images/ebooks/ebook_03.jpg',
    productId: 'ebook_03_quaresma',
    totalDias: 40,
    diasParaLiberar: null,
  ),
  (
    id: ebookLutoId,
    titulo: 'Salmos para atravessar o luto',
    subtitulo: '14 dias para quem perdeu alguém querido.',
    asset: 'assets/ebooks/ebook_04_luto.md',
    capa: 'assets/images/ebooks/ebook_04.jpg',
    productId: null,
    totalDias: 14,
    diasParaLiberar: 0,
  ),
  (
    id: 'ebook_05_noites',
    titulo: 'Salmos para dormir em paz',
    subtitulo: '14 noites de leitura curta para quem deita e não desliga.',
    asset: 'assets/ebooks/ebook_05_noites.md',
    capa: 'assets/images/ebooks/ebook_05.jpg',
    productId: 'ebook_05_noites',
    totalDias: 14,
    diasParaLiberar: null,
  ),
  (
    id: 'ebook_06_protecao',
    titulo: 'Salmos para proteger quem você ama',
    subtitulo: '14 dias de oração por quem você não consegue guardar sozinho.',
    asset: 'assets/ebooks/ebook_06_protecao.md',
    capa: 'assets/images/ebooks/ebook_06.jpg',
    productId: 'ebook_06_protecao',
    totalDias: 14,
    diasParaLiberar: null,
  ),
];

/// Grátis liberados pela Jornada, do mais fácil ao mais difícil (02, depois 01).
final List<Ebook> escadaEbooks = [
  for (final e in catalogoEbooks)
    if ((e.diasParaLiberar ?? 0) > 0) e
]..sort((a, b) => a.diasParaLiberar!.compareTo(b.diasParaLiberar!));

/// Aberto para todos, sem gravar nada (Luto).
bool ebookAberto(Ebook e) => e.diasParaLiberar == 0;

Ebook? ebookPorId(String id) =>
    catalogoEbooks.where((e) => e.id == id).firstOrNull;

/// Ids liberados neste aparelho. Para os pagos será só cache: a Play é a fonte
/// da verdade e o restore recompõe.
class EntitlementsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final atual =
        (prefs.getStringList(AppConstants.prefEntitlements) ?? []).toSet();
    // Quem já apoiou antes de 1.3.0 ganha Noites e Proteção, uma vez só.
    if (!(prefs.getBool(AppConstants.prefEntitlementsMigracaoApoio) ?? false)) {
      if (prefs.getBool(AppConstants.prefApoiou) ?? false) {
        atual.addAll(kEbooksDoApoio);
        await prefs.setStringList(AppConstants.prefEntitlements, atual.toList());
        for (final id in kEbooksDoApoio) {
          AnalyticsService.instance.logEbookUnlocked(id, 0, 'apoio_antigo');
        }
      }
      await prefs.setBool(AppConstants.prefEntitlementsMigracaoApoio, true);
    }
    return atual;
  }

  /// Aberto para todos ou liberado neste aparelho.
  bool tem(Ebook e) =>
      ebookAberto(e) || (state.valueOrNull?.contains(e.id) ?? false);

  /// Libera [id] para sempre. Devolve true se acabou de liberar agora.
  Future<bool> liberar(String id) async {
    await future;
    // state, e não o valor do await: duas chamadas seguidas veriam o mesmo
    // conjunto antigo.
    final atual = state.requireValue;
    if (atual.contains(id)) return false;
    final novo = {...atual, id};
    state = AsyncData(novo);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(AppConstants.prefEntitlements, novo.toList());
    return true;
  }
}

final entitlementsProvider =
    AsyncNotifierProvider<EntitlementsNotifier, Set<String>>(
        EntitlementsNotifier.new);

/// Qual e-book da escada o card da Home mostra: um liberado e ainda fechado
/// (a celebração) primeiro; senão o próximo a conquistar (02, depois 01); com
/// tudo liberado, o primeiro não terminado, ou o último.
Ebook alvoDaEscada({
  required Set<String> liberados,
  required bool Function(Ebook) lido,
  required bool Function(Ebook) aberto,
}) {
  for (final e in escadaEbooks) {
    if (liberados.contains(e.id) && !aberto(e)) return e;
  }
  for (final e in escadaEbooks) {
    if (!liberados.contains(e.id)) return e;
  }
  return escadaEbooks.firstWhere((e) => !lido(e), orElse: () => escadaEbooks.last);
}
