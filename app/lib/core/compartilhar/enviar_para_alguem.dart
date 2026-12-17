import 'package:shared_preferences/shared_preferences.dart';

import '../../data/salmo_do_dia.dart';
import '../constants/app_constants.dart';

/// Texto que acompanha o card. O versículo já está na imagem. O link fica em
/// linha própria e sem pontuação depois, senão o ponto entra no link.
String mensagemEnviar(int numero) =>
    'Lembrei de você. Este salmo é para hoje.\n\n'
    '${AppConstants.urlDoSalmoCompartilhado(numero)}';

/// A oferta "Enviar para alguém" aparece no máximo uma vez por dia civil.
/// Só consulta: quem chama grava com [marcarOfertaEnviar] quando o convite
/// de fato aparece, senão fechar a tela no meio gastaria a cota à toa.
Future<bool> podeOferecerEnviar([DateTime? agora]) async {
  final p = await SharedPreferences.getInstance();
  return p.getInt(AppConstants.prefEnviarOfertaDia) != diaCivil(agora ?? DateTime.now());
}

Future<void> marcarOfertaEnviar([DateTime? agora]) async {
  final p = await SharedPreferences.getInstance();
  await p.setInt(AppConstants.prefEnviarOfertaDia, diaCivil(agora ?? DateTime.now()));
}
