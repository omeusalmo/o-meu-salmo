import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers/salmos_providers.dart';

/// Feature toggle por data: os e-books só aparecem a partir daqui (data local
/// do aparelho). Antes, a Jornada segue contando e a escuta de compras segue
/// viva, mas nenhuma tela, rota ou texto fala de e-book. Para adiar ou
/// antecipar, mude só esta linha.
final kEbooksLiberadosEm = DateTime(2027, 1, 4);

/// Só QA: `--dart-define=EBOOKS_FORCE=true` mostra os e-books antes da data.
/// `!kReleaseMode` garante que um AAB de release nunca respeite isso.
const bool kEbooksForce =
    !kReleaseMode && bool.fromEnvironment('EBOOKS_FORCE');

/// Relógio do portão; testes trocam.
@visibleForTesting
DateTime Function() relogioEbooks = DateTime.now;

/// Os e-books aparecem em [agora]? Compara dia civil local, não instante.
bool ebooksVisiveis(DateTime agora) =>
    kEbooksForce ||
    !DateTime(agora.year, agora.month, agora.day).isBefore(kEbooksLiberadosEm);

/// Versão sem contexto, para rota e Jornada.
bool ebooksVisiveisAgora() => ebooksVisiveis(relogioEbooks());

/// Para widgets. Observa o dia civil: vira à meia-noite / ao voltar ao app.
final ebooksVisiveisProvider = Provider<bool>((ref) {
  ref.watch(diaCivilProvider);
  return ebooksVisiveisAgora();
});
