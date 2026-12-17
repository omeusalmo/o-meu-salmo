import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';

/// Convite discreto, sem recompensa: uma linha com "Enviar para alguém" e um
/// fechar. Cobalt é o único acento.
class EnviarOferta extends StatelessWidget {
  final VoidCallback onEnviar;
  final VoidCallback onFechar;

  const EnviarOferta({super.key, required this.onEnviar, required this.onFechar});

  @override
  Widget build(BuildContext context) {

    final scaler = MediaQuery.textScalerOf(context);
    double ico(double b) => scaler.scale(b).clamp(b, 24.0);

    return Container(
      margin: const EdgeInsets.fromLTRB(AppTheme.sp5, 0, AppTheme.sp5, AppTheme.sp2),
      decoration: BoxDecoration(
        color: context.colorSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: context.colorBorder, width: 0.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Enviar para alguém',
              excludeSemantics: true,
              // excludeSemantics apaga a ação do InkWell: sem isto o TalkBack lê e não aciona.
              onTap: onEnviar,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                onTap: onEnviar,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp4),
                    child: Row(
                      children: [
                        Icon(Icons.ios_share_rounded, size: ico(16), color: context.colorAccentText),
                        const SizedBox(width: AppTheme.sp3),
                        Text(
                          'Enviar para alguém',
                          style: GoogleFonts.instrumentSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: context.colorAccentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Dispensar convite',
            excludeSemantics: true,
            onTap: onFechar,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onFechar,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(Icons.close_rounded, size: ico(18), color: context.colorMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
