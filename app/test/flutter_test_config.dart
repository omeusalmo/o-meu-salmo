import 'dart:async';

import 'package:salmos_app/core/ebooks_gate.dart';

/// Os testes rodam "depois de 04/01/2027": e-books visíveis. Os de portão
/// (`ebooks_gate_test.dart`) trocam o relógio por conta própria.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  relogioEbooks = () => DateTime(2027, 1, 10);
  await testMain();
}
