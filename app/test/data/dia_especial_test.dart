import 'package:flutter_test/flutter_test.dart';

import 'package:salmos_app/data/dia_especial.dart';

import '../a11y/text_scale_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  DiaEspecial? em(int m, int d) => diaEspecialDe(DateTime(2026, m, d));

  test('so 24, 25 e 31/12 sao especiais', () {
    expect(em(12, 23), isNull);
    expect(em(12, 30), isNull);
    expect(em(1, 1), isNull);
    expect(em(6, 24), isNull, reason: 'mes importa');
    expect(em(12, 24)!.sobretitulo, 'Noite de Natal,');
    expect(em(12, 25)!.sobretitulo, 'Dia de Natal,');
    expect(em(12, 31)!.sobretitulo, 'Último dia do ano,');
  });

  test('vale todo ano', () {
    expect(diaEspecialDe(DateTime(2031, 12, 25)), isNotNull);
  });

  test('alvo e visual', () {
    expect(em(12, 24)!.alvo, 'natal');
    expect(em(12, 24)!.visual, VisualEspecial.estrela);
    expect(em(12, 31)!.alvo, 'ano_novo');
    expect(em(12, 31)!.visual, VisualEspecial.aurora);
  });

  test('salmo e versiculo ancora batem com salmos.json', () async {
    await SalmosFixture.aquecer();
    final salmos = await SalmosFixture.repo.getSalmos();
    String ancora(DiaEspecial e) =>
        salmos.firstWhere((s) => s.numero == e.salmo).versiculos[e.versiculo];

    final natal = em(12, 24)!;
    expect(natal.salmo, 96);
    expect(natal.referencia, 'Salmo 96:11');
    expect(ancora(natal), startsWith('Alegrem-se os céus'));
    expect(em(12, 25)!.salmo, 96);

    final novo = em(12, 31)!;
    expect(novo.salmo, 126);
    expect(novo.referencia, 'Salmo 126:5');
    expect(ancora(novo), startsWith('Os que semeiam'));
  });
}
