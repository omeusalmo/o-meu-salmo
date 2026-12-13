import 'package:shared_preferences/shared_preferences.dart';

import '../../data/salmo_do_dia.dart';
import '../constants/app_constants.dart';

/// Texto que acompanha o card. O versículo já está na imagem. O link fica em
/// linha própria e sem pontuação depois, senão o ponto entra no link.
String mensagemEnviar(int numero) =>
    'Lembrei de você. Este salmo é para hoje.\n\n'
    '${AppConstants.urlDoSalmoCompartilhado(numero)}';

/// A oferta "Enviar para alguém" aparece no máximo uma vez por dia civil.
/// Grava na hora de mostrar: quem fecha o app e volta não vê de novo.
Future<bool> podeOferecerEnviar([DateTime? agora]) async {
  final dia = diaCivil(agora ?? DateTime.now());
  final p = await SharedPreferences.getInstance();
  if (p.getInt(AppConstants.prefEnviarOfertaDia) == dia) return false;
  await p.setInt(AppConstants.prefEnviarOfertaDia, dia);
  return true;
}
