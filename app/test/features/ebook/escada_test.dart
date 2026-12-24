import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';
import 'package:salmos_app/features/ebook/ebook_parser.dart';

void main() {
  test('escada: 02 aos 7 dias, 01 aos 14', () {
    expect(escadaEbooks.map((e) => (e.id, e.diasParaLiberar)),
        [(ebookManhasId, 7), (ebookGratisId, 14)]);
  });

  test('só o Luto é aberto; pagos têm productId igual ao id', () {
    expect(catalogoEbooks.where(ebookAberto).map((e) => e.id), [ebookLutoId]);
    for (final e in catalogoEbooks.where((e) => e.productId != null)) {
      expect(e.productId, e.id);
    }
    expect(ebookPorId('ebook_04_luto_x'), isNull);
  });

  group('alvo do card da Home', () {
    Ebook alvo(Set<String> lib, {Set<String> abertos = const {}, Set<String> lidos = const {}}) =>
        alvoDaEscada(
          liberados: lib,
          aberto: (e) => abertos.contains(e.id),
          lido: (e) => lidos.contains(e.id),
        );

    test('nada liberado: 02', () => expect(alvo({}).id, ebookManhasId));
    test('02 liberado e fechado: celebra o 02',
        () => expect(alvo({ebookManhasId}).id, ebookManhasId));
    test('02 aberto: próximo é o 01',
        () => expect(alvo({ebookManhasId}, abertos: {ebookManhasId}).id, ebookGratisId));
    test('tudo liberado e lido: o último', () {
      final t = {ebookManhasId, ebookGratisId};
      expect(alvo(t, abertos: t, lidos: t).id, ebookGratisId);
    });
    test('tudo liberado, 02 não terminado: o 02', () {
      final t = {ebookManhasId, ebookGratisId};
      expect(alvo(t, abertos: t, lidos: {ebookGratisId}).id, ebookManhasId);
    });
  });

  test('diaDa reconhece Dia, Manhã e Noite; Semana não é dia', () {
    List<Bloco> pag(String t) => paginas(parseEbook('## $t\ntexto')).first;
    expect(diaDa(pag('Dia 3 · x')), 3);
    expect(diaDa(pag('Manhã 2 · x')), 2);
    expect(diaDa(pag('Noite 14 · x')), 14);
    expect(diaDa(pag('Semana 1 · x')), isNull);
  });
}
