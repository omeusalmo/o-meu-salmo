import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/theme/app_theme.dart';
import 'package:salmos_app/data/models/salmo.dart';
import 'package:salmos_app/features/compositor/compositor_screen.dart';

double _contraste(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  const salmo = Salmo(
      numero: 92,
      titulo: 't',
      traducao: 'x',
      versiculos: ['v'],
      temas: [],
      audio: '');

  const fundos = {
    'Noite': AppColors.nightBase,
    'Profundo': AppColors.nightPlus,
    'Cobalto': AppColors.cobalt500,
    'Névoa': AppColors.dayBase,
    'Bruma': AppColors.dayPlus,
  };

  for (final e in fundos.entries) {
    testWidgets('ShareCard ${e.key}: textos legíveis', (t) async {
      await t.pumpWidget(MaterialApp(
        home: SizedBox(
          width: 280,
          height: 280,
          child: ShareCard(salmo: salmo, versicoloIdx: 0, fundo: e.value),
        ),
      ));
      Color cor(String txt) => t.widget<Text>(find.text(txt)).style!.color!;
      // referência (11px), verso e "O MEU": 4.5:1; "Salmo" (grande): 3:1.
      expect(_contraste(cor('Salmo 92:1'), e.value), greaterThanOrEqualTo(4.5));
      expect(_contraste(cor('“v”'), e.value), greaterThanOrEqualTo(4.5));
      // "Salmo" (logo) em Noite/Profundo precisa de 4.5 (cobalt350).
      final minSalmo = e.key == 'Noite' || e.key == 'Profundo' ? 4.5 : 3.0;
      expect(_contraste(cor('Salmo'), e.value), greaterThanOrEqualTo(minSalmo));
      if (e.value == AppColors.cobalt500) {
        expect(_contraste(cor('O MEU'), e.value), greaterThanOrEqualTo(4.5));
      }
    });
  }
}
