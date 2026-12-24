#!/bin/sh
# Build de release que SEMPRE inclui os e-books pagos. Falha se a cópia falhar.
set -e
R="$(cd "$(dirname "$0")/.." && pwd)"
"$R/tools/copiar_ebooks_pagos.sh"
cd "$R/app" && flutter build appbundle --release
