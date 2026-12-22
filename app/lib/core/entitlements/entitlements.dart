import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Um e-book do catálogo. [productId] nulo = grátis (liberado pela Jornada).
/// [asset] nulo = conteúdo ainda não entrou no app.
typedef Ebook = ({String id, String titulo, String? asset, String? productId});

const ebookGratisId = 'ebook_01_gratis';

/// Catálogo. Os pagos já carregam o productId da Play (não consumível, separado
/// do apoio consumível) para o dia em que o Billing deles entrar.
///
/// ⚠️ Pago não entra como asset: tudo em assets/ vai dentro do APK e qualquer
/// um lê descompactando. Conteúdo pago vem de fora, depois da compra.
const List<Ebook> catalogoEbooks = [
  (
    id: ebookGratisId,
    titulo: '7 dias de paz com os Salmos',
    asset: 'assets/ebooks/ebook_01_gratis.md',
    productId: null,
  ),
  (
    id: 'ebook_03_quaresma',
    titulo: 'Quaresma',
    asset: null,
    productId: 'ebook_03_quaresma',
  ),
  (
    id: 'ebook_04_luto',
    titulo: 'Luto',
    asset: null,
    productId: 'ebook_04_luto',
  ),
  (
    id: 'ebook_05_noites',
    titulo: 'Noites',
    asset: null,
    productId: 'ebook_05_noites',
  ),
];

Ebook? ebookPorId(String id) =>
    catalogoEbooks.where((e) => e.id == id).firstOrNull;

/// Ids liberados neste aparelho. Para os pagos será só cache: a Play é a fonte
/// da verdade e o restore recompõe.
class EntitlementsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(AppConstants.prefEntitlements) ?? []).toSet();
  }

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
