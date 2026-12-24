import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/data/jornada.dart';

void main() {
  const j5 = (ultimoDia: 100, dias: 5);

  test('primeira vez: 1', () {
    expect(registrarDia(jornadaVazia, 100), (ultimoDia: 100, dias: 1));
  });
  test('mesmo dia: não muda', () => expect(registrarDia(j5, 100), j5));
  test('dia seguinte: +1', () {
    expect(registrarDia(j5, 101), (ultimoDia: 101, dias: 6));
  });
  test('buraco de 1+ dias: recomeça em 1', () {
    expect(registrarDia(j5, 102), (ultimoDia: 102, dias: 1));
    expect(registrarDia(j5, 200), (ultimoDia: 200, dias: 1));
  });
  test('relógio para trás: não muda', () => expect(registrarDia(j5, 99), j5));

  group('sequência efetiva e e-book', () {
    const j7 = (ultimoDia: 100, dias: 7);
    test('leu hoje ou ontem: vale', () {
      expect(sequenciaEfetiva(j7, 100), 7);
      expect(sequenciaEfetiva(j7, 101), 7);
    });
    test('buraco: dias cru gravado não vale (stale)', () {
      expect(sequenciaEfetiva(j7, 102), 0);
      expect(liberaEbook(j7, 102, 7), isFalse);
    });
    test('vazia: 0', () => expect(sequenciaEfetiva(jornadaVazia, 5), 0));
    test('libera ao chegar em 7, não em 6', () {
      const seis = (ultimoDia: 99, dias: 6);
      expect(liberaEbook(seis, 99, 7), isFalse);
      expect(liberaEbook(registrarDia(seis, 100), 100, 7), isTrue);
    });
    test('quebrou no dia 6: recomeça e não libera', () {
      const seis = (ultimoDia: 99, dias: 6);
      final depois = registrarDia(seis, 101);
      expect(depois.dias, 1);
      expect(liberaEbook(depois, 101, 7), isFalse);
    });
  });
}
