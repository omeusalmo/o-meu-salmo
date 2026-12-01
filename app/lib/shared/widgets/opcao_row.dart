import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';

/// Linha de escolha única (tema, sentimento, horário do aviso).
class OpcaoRow extends StatelessWidget {
  final String label;
  final bool selecionado;
  final VoidCallback onTap;

  const OpcaoRow({
    super.key,
    required this.label,
    required this.selecionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accentText = context.colorAccentText;
    // Tinte do acento a 10% no escuro / 8% no claro. É preenchimento, mas leva
    // texto de acento por cima, não creme: no escuro compõe #20264C e o
    // cobalt350 sobre ele dá 4.72:1, passa AA.
    final fundoSelecionado = accentText.withAlpha(context.isDark ? 26 : 20);

    return MergeSemantics(
      child: Semantics(
        // Sem isto o TalkBack perde o "1 de 3" que o SegmentedButton dava de
        // graça, e a pessoa não sabe quantas opções existem.
        inMutuallyExclusiveGroup: true,
        selected: selecionado,
        button: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp2),
          child: Material(
            color: selecionado ? fundoSelecionado : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.sp2,
                  vertical: AppTheme.sp3,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: GoogleFonts.instrumentSans(
                          fontSize: 15,
                          fontWeight:
                              selecionado ? FontWeight.w500 : FontWeight.w400,
                          color:
                              selecionado ? accentText : context.colorTitle,
                        ),
                      ),
                    ),
                    // Marca de seleção: o estado não pode depender só de cor.
                    if (selecionado)
                      Icon(Icons.check_rounded, size: 20, color: accentText),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
