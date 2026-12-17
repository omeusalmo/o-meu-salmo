import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../core/compartilhar/enviar_para_alguem.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../shared/widgets/circle_icon_button.dart';
import '../../shared/widgets/error_state_view.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/salmo.dart';
import '../../data/providers/salmos_providers.dart';
import '../../shared/widgets/eyebrow_label.dart';

// Fundos disponíveis pro card de compartilhamento — constantes fixas, não
// fazem parte do estado da tela (por isso ficam fora de _CompositorBody).
const _fundos = [
  AppColors.nightBase, // Noite
  AppColors.nightPlus, // Profundo
  AppColors.cobalt500, // Cobalto
  AppColors.dayBase, // Névoa (day-base)
  AppColors.dayPlus, // Bruma (day-plus)
];
const _fundoLabels = ['Noite', 'Profundo', 'Cobalto', 'Névoa', 'Bruma'];

class CompositorScreen extends ConsumerStatefulWidget {
  final int numero;

  const CompositorScreen({super.key, required this.numero});

  @override
  ConsumerState<CompositorScreen> createState() => _CompositorScreenState();
}

class _CompositorScreenState extends ConsumerState<CompositorScreen> {
  final _cardKey = GlobalKey();
  int _versicoloIdx = 0;
  int _fundoIdx = 0;
  bool _sharing = false; // guarda contra toque duplo (geração + share sheet)
  bool _preparing = false; // só enquanto a imagem é gerada
  bool _status = false; // false: 1:1, true: 9:16 (Status do WhatsApp)

  Future<void> _share(Salmo salmo) async {
    if (_sharing) return;
    setState(() => _sharing = _preparing = true);
    // O mínimo de exibição conta a partir do frame em que o estado aparece.
    await WidgetsBinding.instance.endOfFrame;
    final relogio = Stopwatch()..start();

    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      // O boundary tem sempre o tamanho de design (300 de largura): 1:1 sai
      // 1080x1080 e 9:16 sai 1080x1920, em qualquer tela.
      final image =
          await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;

      final png = bytes.buffer.asUint8List();
      // Tempo mínimo de exibição do "Preparando imagem…" (só se acabou antes).
      final falta = 500 - relogio.elapsedMilliseconds;
      if (falta > 0) await Future<void>.delayed(Duration(milliseconds: falta));
      if (mounted) setState(() => _preparing = false);
      if (salmo.versiculos.isEmpty) return;
      final idx = _versicoloIdx.clamp(0, salmo.versiculos.length - 1);
      final refStr = 'Salmo ${salmo.numero}:${idx + 1}';

      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(png,
                mimeType: 'image/png', name: 'salmo_${salmo.numero}.png')
          ],
          text: mensagemEnviar(salmo.numero),
          subject: refStr,
        ),
      );
      // `unavailable` (plataforma não informa a ação) conta: só `dismissed` é
      // cancelamento certo.
      if (result.status != ShareResultStatus.dismissed) {
        AnalyticsService.instance.logPsalmShared(
          salmo.numero,
          _versicoloIdx,
          _fundoLabels[_fundoIdx],
          format: _status ? 'status_9x16' : 'square',
        );
      }
    } catch (_) {
      // Cancelamento ou erro — silencioso
    } finally {
      if (mounted) setState(() => _sharing = _preparing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncSalmo = ref.watch(salmoDetalheProvider(widget.numero));
    final bg = context.colorBg;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: asyncSalmo.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: context.colorAccent,
              strokeWidth: 1.5,
            ),
          ),
          error: (_, __) => const _ErrorView(),
          data: (salmo) => salmo == null
              ? const _ErrorView()
              : _CompositorBody(
                  salmo: salmo,
                  cardKey: _cardKey,
                  versicoloIdx: _versicoloIdx,
                  fundoIdx: _fundoIdx,
                  preparing: _preparing,
                  status: _status,
                  onStatusChanged: (v) => setState(() => _status = v),
                  onVersicoloChanged: (i) => setState(() => _versicoloIdx = i),
                  onFundoChanged: (i) => setState(() => _fundoIdx = i),
                  onShare: () => _share(salmo),
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _CompositorBody extends StatelessWidget {
  final Salmo salmo;
  final GlobalKey cardKey;
  final int versicoloIdx;
  final int fundoIdx;
  final bool preparing;
  final bool status;
  final ValueChanged<bool> onStatusChanged;
  final ValueChanged<int> onVersicoloChanged;
  final ValueChanged<int> onFundoChanged;
  final VoidCallback onShare;

  const _CompositorBody({
    required this.salmo,
    required this.cardKey,
    required this.versicoloIdx,
    required this.fundoIdx,
    required this.preparing,
    required this.status,
    required this.onStatusChanged,
    required this.onVersicoloChanged,
    required this.onFundoChanged,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final border = context.colorBorder;

    return Column(
      children: [
        const _Header(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppTheme.sp4),

                  const EyebrowLabel('Formato'),
                  const SizedBox(height: AppTheme.sp3),
                  FormatoSelector(status: status, onChanged: onStatusChanged),
                  const SizedBox(height: AppTheme.sp4),

                  // Preview 9:16 limitado a 55% da área rolável para "Fundo" caber
                  // sem rolar. O PNG não depende disso: _share exporta com
                  // pixelRatio = 1080 / largura, então sai 1080x1920 sempre.
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: status ? 300 : double.infinity,
                        maxHeight:
                            status ? box.maxHeight * 0.55 : double.infinity,
                      ),
                      // Borda fora do RepaintBoundary: não entra no PNG exportado.
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          border: _fundos[fundoIdx] ==
                                  Theme.of(context).scaffoldBackgroundColor
                              ? Border.all(color: context.colorMuted)
                              : null,
                        ),
                        child: AspectRatio(
                          aspectRatio: status ? 9 / 16 : 1,
                          // Card diagramado no tamanho de design; a prévia só
                          // escala por fora do RepaintBoundary.
                          child: FittedBox(
                            child: SizedBox(
                              width: kCardLargura,
                              height: status ? kCardAltura916 : kCardLargura,
                              child: RepaintBoundary(
                                key: cardKey,
                                child: ShareCard(
                                  salmo: salmo,
                                  versicoloIdx: versicoloIdx,
                                  fundo: _fundos[fundoIdx],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: AppTheme.sp6),

                  const EyebrowLabel('Fundo'),
                  const SizedBox(height: AppTheme.sp3),
                  FundoChips(
                    selected: fundoIdx,
                    onChanged: onFundoChanged,
                  ),

                  const SizedBox(height: AppTheme.sp6),

                  const EyebrowLabel('Versículo'),
                  const SizedBox(height: AppTheme.sp3),
                  ...salmo.versiculos
                      .asMap()
                      .entries
                      .map((e) => _VersicoloOption(
                            index: e.key,
                            texto: e.value,
                            selected: e.key == versicoloIdx,
                            onTap: () => onVersicoloChanged(e.key),
                          )),

                  const SizedBox(height: AppTheme.sp8),
                ],
              ),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: border, width: 0.5)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppTheme.sp5,
            AppTheme.sp4,
            AppTheme.sp5,
            AppTheme.sp5,
          ),
          child: ShareButton(preparing: preparing, onTap: onShare),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Card de imagem (capturado via RepaintBoundary)
// ─────────────────────────────────────────────────────────────────────────────

/// Tamanho lógico de design do card (prévia e PNG saem idênticos em qualquer
/// tela). Exportado com pixelRatio 1080 / 300 = 3.6.
@visibleForTesting
const kCardLargura = 300.0;
@visibleForTesting
const kCardAltura916 = kCardLargura * 16 / 9;

/// Card exportado como imagem: não escala com a fonte do sistema.
@visibleForTesting
class ShareCard extends StatelessWidget {
  final Salmo salmo;
  final int versicoloIdx;
  final Color fundo;

  const ShareCard({
    super.key,
    required this.salmo,
    required this.versicoloIdx,
    required this.fundo,
  });

  @override
  Widget build(BuildContext context) {
    final verse = salmo.versiculos.isNotEmpty
        ? salmo.versiculos[versicoloIdx.clamp(0, salmo.versiculos.length - 1)]
        : '';

    final isLightBg = fundo.computeLuminance() > 0.5;
    final isCobalt = fundo == AppColors.cobalt500;
    final verseColor = isLightBg
        ? AppColors.goldInk
        : isCobalt
            ? AppColors.goldOnCobalt
            : AppColors.gold;
    final eyebrowColor = isLightBg
        ? AppColors.dayMuted
        : isCobalt
            ? AppColors.nightCream
            : AppColors.cobalt350;
    final logoWordColor = isLightBg
        ? AppColors.dayTitle.withAlpha(153)
        : isCobalt
            ? AppColors.nightCream
            : AppColors.nightCream.withAlpha(153);
    final logoSalmoColor = isLightBg
        ? AppColors.cobalt500
        : fundo == AppColors.cobalt500
            ? AppColors.nightCream
            : AppColors.cobalt350;

    TextStyle verseStyle(double size) => GoogleFonts.cormorant(
          fontSize: size,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w400,
          color: verseColor,
          height: 1.6,
        );

    return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: LayoutBuilder(builder: (context, box) {
          // Status 9:16: zona segura do WhatsApp (barra/avatar no topo,
          // campo de resposta embaixo) = 11% da altura.
          final vPad = box.maxHeight > box.maxWidth * 1.2
              ? box.maxHeight * 0.11
              : AppTheme.sp8;
          return Container(
            width: double.infinity,
            height: double.infinity,
            color: fundo,
            padding:
                EdgeInsets.symmetric(horizontal: AppTheme.sp8, vertical: vPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Miolo centralizado; encolhe se o versículo for longo demais
                // para o card (nunca estoura).
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      // Maior fonte (22 → 14) em que o verso + referência cabem.
                      var verseSize = 22.0;
                      for (; verseSize > 14; verseSize--) {
                        final tp = TextPainter(
                          text: TextSpan(
                              text: '“$verse”', style: verseStyle(verseSize)),
                          textDirection: TextDirection.ltr,
                        )..layout(maxWidth: c.maxWidth);
                        // 24 ≈ sp4 + linha da referência (11px).
                        if (tp.height + 24 <= c.maxHeight) break;
                      }
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: c.maxWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Versículo
                              Text(
                                '“$verse”',
                                key: const Key('share_verse'),
                                style: verseStyle(verseSize),
                              ),
                              const SizedBox(height: AppTheme.sp4),

                              // Referência
                              Text(
                                'Salmo ${salmo.numero}:${versicoloIdx + 1}',
                                style: GoogleFonts.instrumentSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  color: eyebrowColor,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Logotipo
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'O MEU',
                      style: GoogleFonts.instrumentSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                        color: logoWordColor,
                        letterSpacing: 10 * 0.34,
                      ),
                    ),
                    Text(
                      'Salmo',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w500,
                        color: logoSalmoColor,
                        height: 0.9,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }));
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// Linha de fundos. Wrap: com fonte grande quebra de linha em vez de estourar.
@visibleForTesting
class FundoChips extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onChanged;
  const FundoChips({super.key, this.selected = 0, this.onChanged = _noop});
  static void _noop(int _) {}

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: AppTheme.sp3,
        runSpacing: AppTheme.sp3,
        children: List.generate(
            _fundos.length,
            (i) => _FundoChip(
                  color: _fundos[i],
                  label: _fundoLabels[i],
                  selected: i == selected,
                  onTap: () => onChanged(i),
                )),
      );
}

class _FundoChip extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FundoChip({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // colorBorder (1.6:1 no escuro) não chega a 3:1 (WCAG 1.4.11) e a amostra
    // "Noite" some no fundo. Em repouso usa colorMuted, que passa nos dois modos.
    final border = context.colorMuted;
    final accent = context.colorAccent;
    final lblClr = context.colorText;
    final check = color.computeLuminance() > 0.5
        ? AppColors.dayTitle
        : AppColors.nightCream;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: AppTheme.durFast,
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(
                color: selected ? accent : border,
                width: selected ? 2 : 1,
              ),
            ),
            // Check: a seleção não depende só de cor (igual ao _FormatoChip).
            child: selected
                ? Icon(Icons.check_rounded, size: 20, color: check)
                : null,
          ),
          const SizedBox(height: AppTheme.sp1 + 2),
          Text(
            label,
            style: GoogleFonts.instrumentSans(
              fontSize: 13,
              color: selected ? accent : lblClr,
              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

/// Seletor de formato. Wrap: com fonte grande/tela estreita o 2º chip quebra
/// de linha em vez de estourar ou esticar.
@visibleForTesting
class FormatoSelector extends StatelessWidget {
  final bool status;
  final ValueChanged<bool> onChanged;

  const FormatoSelector(
      {super.key, required this.status, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppTheme.sp3,
      runSpacing: AppTheme.sp2,
      children: [
        _FormatoChip(
            label: 'Quadrado',
            selected: !status,
            onTap: () => onChanged(false)),
        _FormatoChip(
            label: 'Status 9:16',
            selected: status,
            onTap: () => onChanged(true)),
      ],
    );
  }
}

class _FormatoChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FormatoChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.colorAccent;
    final checkSize =
        MediaQuery.textScalerOf(context).scale(16).clamp(16.0, 24.0);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Formato $label',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppTheme.durFast,
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          // Compensa a borda fina (0.5 vs 2) para a largura não mudar.
          padding: EdgeInsets.symmetric(
              horizontal: AppTheme.sp4 + (selected ? 0 : 1.5)),
          // Sem alignment: Container com alignment estica até a largura máxima.
          // O Row (min) centraliza na vertical dentro do minHeight de 48.
          decoration: BoxDecoration(
            color: selected ? accent.withAlpha(26) : context.colorSurface,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            // 2px como no _FundoChip; o check dá um sinal que não é só cor
            // (no escuro, borda selecionada x não selecionada fica em 2.25:1).
            border: Border.all(
              color: selected ? accent : context.colorBorder,
              width: selected ? 2 : 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Espaço do check reservado dos dois lados: largura não pula e o
              // rótulo fica centralizado.
              Opacity(
                opacity: selected ? 1 : 0,
                child: Icon(Icons.check_rounded,
                    size: checkSize, color: context.colorAccentText),
              ),
              const SizedBox(width: AppTheme.sp1),
              Text(
                label,
                style: GoogleFonts.instrumentSans(
                  fontSize: 14,
                  color: selected ? context.colorAccentText : context.colorText,
                  // Peso fixo: trocar o peso mudaria a largura do chip.
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: AppTheme.sp1),
              SizedBox(width: checkSize),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersicoloOption extends StatelessWidget {
  final int index;
  final String texto;
  final bool selected;
  final VoidCallback onTap;

  const _VersicoloOption({
    required this.index,
    required this.texto,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final surface = context.colorSurface;
    final border = context.colorBorder;
    final accent = context.colorAccent;
    final textClr = context.colorText;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppTheme.durFast,
        margin: const EdgeInsets.only(bottom: AppTheme.sp2),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.sp4,
          vertical: AppTheme.sp3,
        ),
        decoration: BoxDecoration(
          color: selected ? accent.withAlpha(26) : surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(
            color: selected ? accent : border,
            width: selected ? 1 : 0.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 20,
              child: Text(
                '${index + 1}',
                style: GoogleFonts.instrumentSans(
                  fontSize: 10,
                  // Sobre o tinte da linha selecionada, o acento de
                  // preenchimento dava 3.27:1 no escuro.
                  color: context.colorAccentText,
                ),
              ),
            ),
            const SizedBox(width: AppTheme.sp2),
            Expanded(
              child: Text(
                texto,
                style: GoogleFonts.cormorant(
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                  color: textClr,
                  height: 1.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final border = context.colorBorder;
    final muted = context.colorMuted;
    final titleClr = context.colorTitle;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.sp3,
        AppTheme.sp1 + 2,
        AppTheme.sp5,
        AppTheme.sp3,
      ),
      child: Row(
        children: [
          CircleIconButton(
            onTap: () => context.popOrGo('/salmos'),
            semanticsLabel: 'Voltar',
            child:
                Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: muted),
          ),
          const SizedBox(width: AppTheme.sp3),
          Text(
            'Compositor',
            style: GoogleFonts.playfairDisplay(
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: titleClr,
              letterSpacing: -0.33,
            ),
          ),
        ],
      ),
    );
  }
}

@visibleForTesting
class ShareButton extends StatelessWidget {
  final bool preparing;
  final VoidCallback onTap;

  const ShareButton({super.key, required this.preparing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = context.colorAccent;

    final texto = preparing ? 'Preparando imagem…' : 'Enviar';
    return Semantics(
      button: true,
      enabled: !preparing,
      liveRegion: preparing,
      label: texto,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: preparing ? null : onTap,
        child: AnimatedContainer(
          duration: AppTheme.durFast,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: AppTheme.sp3 + 2),
          decoration: BoxDecoration(
            color: preparing ? accent.withAlpha(128) : accent,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            boxShadow: preparing
                ? null
                : [
                    BoxShadow(
                      color: AppColors.cobalt600.withAlpha(77),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                preparing
                    ? SizedBox.square(
                        key: const Key('share_spinner'),
                        dimension: MediaQuery.textScalerOf(context)
                            .scale(16)
                            .clamp(16.0, 24.0),
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.nightCream,
                        ),
                      )
                    : const Icon(
                        Icons.ios_share_rounded,
                        size: 16,
                        color: AppColors.nightCream,
                      ),
                const SizedBox(width: AppTheme.sp2),
                Text(
                  texto,
                  style: AppTheme.emphasisTracked15(AppColors.nightCream),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView();

  @override
  Widget build(BuildContext context) => ErrorStateView(
        titulo: 'Não foi possível abrir o compositor',
        mensagem: 'Feche e tente de novo.',
        icon: Icons.image_not_supported_outlined,
        acaoLabel: 'Fechar',
        onAcao: () => context.pop(),
      );
}
