import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/data/providers/ebook_provider.dart';
import 'package:salmos_app/features/ebook/ebook_parser.dart';

void main() {
  test('parser: trecho com ##, >, lista, **negrito** e *itálico*', () {
    final b = parseEbook('''
# Título

## Dia 1 · Pare aqui

*Para quando tudo acelera.*

> Deus é o nosso refúgio.
>
> Salmo 46.1 · Almeida

**Reflexão**

Texto com **forte** e *leve*.

1. Primeiro.
- Item.

---
''');
    expect(b.map((x) => x.tipo), [
      TipoBloco.h1,
      TipoBloco.h2,
      TipoBloco.p,
      TipoBloco.verso,
      TipoBloco.ref,
      TipoBloco.h3,
      TipoBloco.p,
      TipoBloco.item,
      TipoBloco.item,
    ]);
    expect(b[5].texto, 'Reflexão');
    expect(trechos('Texto com **forte** e *leve*.'), [
      (texto: 'Texto com ', negrito: false, italico: false),
      (texto: 'forte', negrito: true, italico: false),
      (texto: ' e ', negrito: false, italico: false),
      (texto: 'leve', negrito: false, italico: true),
      (texto: '.', negrito: false, italico: false),
    ]);
  });

  test('asset real: uma página por ##, os 7 dias achados', () {
    final pags = paginas(parseEbook(
        File('assets/ebooks/ebook_01_gratis.md').readAsStringSync()));
    expect(pags.first.first.tipo, TipoBloco.h1, reason: 'o # abre a 1ª página');
    expect([for (final p in pags) diaDa(p)].whereType<int>(),
        [1, 2, 3, 4, 5, 6, 7]);
  });

  group('estado do card', () {
    const nunca = (aberto: false, diasLidos: <int>{});
    test('5 estados', () {
      expect(estadoEbook(sequencia: 0, liberado: false, progresso: nunca),
          EstadoEbook.bloqueado);
      expect(estadoEbook(sequencia: 3, liberado: false, progresso: nunca),
          EstadoEbook.progresso);
      expect(estadoEbook(sequencia: 7, liberado: true, progresso: nunca),
          EstadoEbook.novo);
      expect(
          estadoEbook(
              sequencia: 0,
              liberado: true,
              progresso: (aberto: true, diasLidos: {1, 2})),
          EstadoEbook.liberado,
          reason: 'sequência quebrada depois não tira o e-book');
      expect(
          estadoEbook(
              sequencia: 0,
              liberado: true,
              progresso: (aberto: true, diasLidos: {1, 2, 3, 4, 5, 6, 7})),
          EstadoEbook.lido);
    });
    test('próximo dia = primeiro não lido', () {
      expect(proximoDia({}), 1);
      expect(proximoDia({1, 2, 4}), 3);
      expect(proximoDia({1, 2, 3, 4, 5, 6, 7}), 1);
    });
  });
}
