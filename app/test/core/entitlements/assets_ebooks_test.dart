import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/entitlements/entitlements.dart';

/// Todo e-book do catálogo precisa estar no bundle.
/// ⚠️ Falha num clone sem o conteúdo pago (03, 05, 06 não estão no git): rode
/// `tools/copiar_ebooks_pagos.sh` antes. É de propósito: build sem pago não passa.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final e in catalogoEbooks) {
    test('asset de ${e.id} carrega', () async {
      expect((await rootBundle.loadString(e.asset)).trim(), isNotEmpty);
    });
  }
}
