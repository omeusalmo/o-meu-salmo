import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/apoio/apoio_service.dart';
import '../../core/apoio/compra_service.dart';
import '../../core/constants/copy_apoio.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import 'apoio_sheet.dart';

/// Card discreto de apoio na Home.
///
/// Contorno (1px) e fundo transparente, nunca preenchido: ele não pode competir com o
/// Salmo do dia, que é o motivo de a pessoa ter aberto o app. Fica abaixo do
/// conteúdo, sempre.
///
/// Tocar em "Apoiar o app" abre o passo do valor direto — quem toca num card que
/// já diz "apoie o app" não precisa da pergunta de sentimento antes.
class ApoioCardHome extends StatefulWidget {
  /// Chamado depois do X, para a Home tirar o card da árvore.
  final VoidCallback onDispensar;

  /// Injetável em teste. Em produção é o Google Play Billing.
  final CompraApoio Function()? criarCompra;

  const ApoioCardHome({
    super.key,
    required this.onDispensar,
    this.criarCompra,
  });

  @override
  State<ApoioCardHome> createState() => _ApoioCardHomeState();
}

class _ApoioCardHomeState extends State<ApoioCardHome> {
  @override
  void initState() {
    super.initState();
    ApoioService.instance.registrarCardExibido();
  }

  Future<void> _abrir() async {
    HapticFeedback.selectionClick();
    AnalyticsService.instance.logHomeTap('apoiar');
    await mostrarApoioSheet(
      context,
      comPergunta: false,
      compra: (widget.criarCompra ?? CompraApoioPlay.new)(),
      origem: 'card',
    );
    // Apoiou pelo card: o card não deveria continuar na tela.
    if (mounted && await ApoioService.instance.mostrarCard() == false) {
      widget.onDispensar();
    }
  }

  Future<void> _dispensar() async {
    HapticFeedback.lightImpact();
    await ApoioService.instance.dispensarCard();
    widget.onDispensar();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: context.colorBorder),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.sp5,
              AppTheme.sp5,
              AppTheme.sp5,
              AppTheme.sp2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  // Abre espaço para o X sem largura fixa.
                  padding: const EdgeInsets.only(right: AppTheme.sp10),
                  child: Text(
                    CopyApoio.cardCorpo,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 14,
                      height: 1.5,
                      color: context.colorText,
                    ),
                  ),
                ),
                // Link, não botão: o preenchido é do Salmo do dia.
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: _abrir,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: 1,
                          child: Text(
                            CopyApoio.cardCta,
                            style: GoogleFonts.instrumentSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.colorAccentText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: AppTheme.sp1,
            right: AppTheme.sp1,
            // MergeSemantics junta o rótulo com a ação de toque num nó só.
            // excludeSemantics derrubaria a ação junto com o ícone.
            child: MergeSemantics(
              child: Semantics(
                label: CopyApoio.cardDispensar,
                button: true,
                child: InkWell(
                  onTap: _dispensar,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: context.colorMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
