import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/compartilhar/enviar_para_alguem.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('oferta aparece no máximo 1 vez por dia e volta no dia seguinte', () async {
    final manha = DateTime(2026, 12, 13, 8);
    final noite = DateTime(2026, 12, 13, 23, 59);
    final amanha = DateTime(2026, 12, 14, 0, 1);

    expect(await podeOferecerEnviar(manha), isTrue);
    // Consultar não gasta a cota: só marcar gasta.
    expect(await podeOferecerEnviar(manha), isTrue);
    await marcarOfertaEnviar(manha);
    expect(await podeOferecerEnviar(noite), isFalse);
    expect(await podeOferecerEnviar(amanha), isTrue);
  });

  test('mensagem tem a frase pronta e o link com utm_source=share', () {
    final m = mensagemEnviar(23);
    expect(m, startsWith('Lembrei de você. Este salmo é para hoje.'));
    expect(m, contains('https://omeusalmo.com.br/salmos/23?utm_source=share'));
    // Link em linha própria e último, sem pontuação colada.
    expect(m.split('\n').last, startsWith('https://'));
    expect(m, isNot(contains('—')));
  });
}
