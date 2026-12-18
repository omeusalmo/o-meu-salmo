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
}
