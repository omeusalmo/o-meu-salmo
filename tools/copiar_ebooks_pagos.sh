#!/bin/sh
# Copia o conteúdo dos e-books PAGOS (fora do git) para app/assets/ebooks/.
# Rodar antes de todo `flutter build appbundle`. Falha se algum faltar.
# Uso: EBOOKS_DIR=/caminho/ebooks tools/copiar_ebooks_pagos.sh
set -e
ORIGEM="${EBOOKS_DIR:-$HOME/Dropbox/Claude/o-meu-salmo/ebooks}"
DEST="$(cd "$(dirname "$0")/.." && pwd)/app/assets/ebooks"
for par in 03:quaresma 05:noites 06:protecao; do
  n="${par%%:*}"; slug="${par##*:}"
  src="$ORIGEM/ebook-$n-$slug/conteudo.md"
  [ -s "$src" ] || { echo "FALTA: $src" >&2; exit 1; }
  cp "$src" "$DEST/ebook_${n}_${slug}.md"
  echo "ok: ebook_${n}_${slug}.md"
done
