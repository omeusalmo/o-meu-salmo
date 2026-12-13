import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:salmos_app/shared/widgets/enviar_oferta.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('TalkBack consegue acionar enviar e dispensar', (t) async {
    final h = t.ensureSemantics();
    var enviou = 0, fechou = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: EnviarOferta(onEnviar: () => enviou++, onFechar: () => fechou++),
      ),
    ));

    for (final label in ['Enviar para alguém', 'Dispensar convite']) {
      final node = t.getSemantics(find.bySemanticsLabel(label));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
          reason: '$label sem ação de toque para leitor de tela');
      t.binding.pipelineOwner.semanticsOwner!
          .performAction(node.id, SemanticsAction.tap);
    }
    expect((enviou, fechou), (1, 1));
    h.dispose();
  });
}
