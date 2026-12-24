/// Markdown mínimo dos e-books: `#`, `##`, linha toda em `**negrito**` (vira
/// subtítulo), `>` (versículo; a linha "Salmo ..." dentro dele é a referência),
/// listas `-` e `1.`, `*itálico*` e `**negrito**` inline. `---` é ignorado: a
/// quebra visual é a própria página do leitor.
library;

enum TipoBloco { h1, h2, h3, verso, ref, item, p }

typedef Bloco = ({TipoBloco tipo, String texto});

List<Bloco> parseEbook(String md) {
  final blocos = <Bloco>[];
  for (final bruta in md.split('\n')) {
    final l = bruta.trim();
    if (l.isEmpty || l == '---' || l == '>') continue;
    final Bloco b;
    if (l.startsWith('## ')) {
      b = (tipo: TipoBloco.h2, texto: l.substring(3));
    } else if (l.startsWith('# ')) {
      b = (tipo: TipoBloco.h1, texto: l.substring(2));
    } else if (l.startsWith('>')) {
      final t = l.substring(1).trim();
      b = (
        tipo: t.startsWith('Salmo ') ? TipoBloco.ref : TipoBloco.verso,
        texto: t,
      );
    } else if (l.startsWith('- ')) {
      b = (tipo: TipoBloco.item, texto: '•  ${l.substring(2)}');
    } else if (RegExp(r'^\d+\. ').hasMatch(l)) {
      b = (tipo: TipoBloco.item, texto: l);
    } else if (RegExp(r'^\*\*[^*]+\*\*$').hasMatch(l)) {
      b = (tipo: TipoBloco.h3, texto: l.substring(2, l.length - 2));
    } else {
      b = (tipo: TipoBloco.p, texto: l);
    }
    blocos.add(b);
  }
  return blocos;
}

/// Uma página por `##`. O que vem antes do primeiro `##` (o `#` e a linha de
/// abertura) vai junto com ele.
List<List<Bloco>> paginas(List<Bloco> blocos) {
  final out = <List<Bloco>>[[]];
  for (final b in blocos) {
    if (b.tipo == TipoBloco.h2 && out.last.any((x) => x.tipo == TipoBloco.h2)) {
      out.add([]);
    }
    out.last.add(b);
  }
  return out;
}

/// Título da página (o `##`).
String tituloDa(List<Bloco> pagina) => pagina
    .firstWhere((b) => b.tipo == TipoBloco.h2, orElse: () => pagina.first)
    .texto;

/// Número do dia ("## Dia 3", "## Manhã 2", "## Noite 5"), ou null se a página não é um dia.
int? diaDa(List<Bloco> pagina) {
  final m = RegExp(r'^(?:Dia|Manhã|Noite) (\d+)').firstMatch(tituloDa(pagina));
  return m == null ? null : int.parse(m.group(1)!);
}

/// Trechos inline: `(texto, negrito, italico)`.
typedef Trecho = ({String texto, bool negrito, bool italico});

List<Trecho> trechos(String s) {
  final out = <Trecho>[];
  var i = 0;
  for (final m in RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*').allMatches(s)) {
    if (m.start > i) {
      out.add((texto: s.substring(i, m.start), negrito: false, italico: false));
    }
    out.add(m.group(1) != null
        ? (texto: m.group(1)!, negrito: true, italico: false)
        : (texto: m.group(2)!, negrito: false, italico: true));
    i = m.end;
  }
  if (i < s.length) {
    out.add((texto: s.substring(i), negrito: false, italico: false));
  }
  return out;
}
