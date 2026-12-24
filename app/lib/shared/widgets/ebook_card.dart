import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/copy_ebook.dart';
import '../../core/entitlements/entitlements.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/ebook_provider.dart';
import 'eyebrow_label.dart';

/// Card do e-book grátis na Home, em 5 estados (ver [EstadoEbook]).
///
/// Um alvo só: o card inteiro é o botão, como o Respirar. Contorno de 1px e
/// fundo transparente, porque nasce dentro da folha tonal. Só o estado "novo"
/// ganha borda de acento e um botão preenchido.
class EbookCardHome extends StatefulWidget {
  /// O e-book da escada que o card mostra (02 aos 7 dias, 01 aos 14).
  final Ebook ebook;
  final EstadoEbook estado;

  /// Sequência efetiva.
  final int sequencia;
  final bool leuHoje;

  /// Dia em que a pessoa parou (estado liberado).
  final int proximoDia;

  /// Liberou nesta sessão: mostra "Sete dias seguidos." e dá um háptico.
  final bool celebrar;

  /// Bloqueado e progresso abrem a explicação; os outros, o leitor com a
  /// origem para o analytics.
  final void Function(String origem) onAbrir;

  /// Chamado ao aparecer e a cada troca de estado.
  final VoidCallback? onVisto;

  /// "Ver todos os e-books".
  final VoidCallback? onVerTodos;

  const EbookCardHome({
    super.key,
    required this.ebook,
    required this.estado,
    required this.sequencia,
    required this.leuHoje,
    required this.proximoDia,
    required this.onAbrir,
    this.celebrar = false,
    this.onVisto,
    this.onVerTodos,
  });

  @override
  State<EbookCardHome> createState() => _EbookCardHomeState();
}

class _EbookCardHomeState extends State<EbookCardHome> {
  /// Uma vez por processo: o card monta de novo a cada volta à Home.
  static bool _vibrou = false;

  @override
  void initState() {
    super.initState();
    if (widget.celebrar && !_vibrou) {
      _vibrou = true;
      HapticFeedback.selectionClick();
    }
    widget.onVisto?.call();
  }

  @override
  void didUpdateWidget(EbookCardHome antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.estado != widget.estado) widget.onVisto?.call();
  }

  void _tocar() {
    HapticFeedback.selectionClick();
    switch (widget.estado) {
      case EstadoEbook.bloqueado:
      case EstadoEbook.progresso:
        mostrarComoFuncionaSheet(context, widget.ebook.diasParaLiberar!);
      case EstadoEbook.novo:
        widget.onAbrir('card_novo');
      case EstadoEbook.liberado:
        widget.onAbrir('card_continuar');
      case EstadoEbook.lido:
        widget.onAbrir('card_reler');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final novo = e == EstadoEbook.novo;
    final meta = widget.ebook.diasParaLiberar!;
    final titulo = widget.ebook.titulo;
    final seq = widget.sequencia.clamp(0, meta);

    final corpo = switch (e) {
      EstadoEbook.bloqueado => CopyEbook.bloqueadoCorpo(meta),
      EstadoEbook.progresso =>
        widget.leuHoje ? CopyEbook.faltam(meta - seq) : CopyEbook.faltaHoje,
      EstadoEbook.novo => CopyEbook.novoCorpo,
      EstadoEbook.liberado => null,
      EstadoEbook.lido => CopyEbook.lidoCorpo,
    };
    final acao = switch (e) {
      EstadoEbook.liberado => CopyEbook.continuar(widget.proximoDia),
      EstadoEbook.lido => CopyEbook.lidoCta,
      _ => null,
    };
    final rotulo = [
      if (novo) CopyEbook.novoSelo,
      if (novo && widget.celebrar) CopyEbook.celebracao(meta),
      '${CopyEbook.eyebrow}: $titulo',
      if (e == EstadoEbook.bloqueado || e == EstadoEbook.progresso)
        CopyEbook.contador(seq, meta),
      if (corpo != null) corpo,
      if (acao != null) acao,
      if (novo) CopyEbook.novoCta,
    ].join('. ');

    final animar = !MediaQuery.of(context).disableAnimations;

    final card = Semantics(
      label: rotulo,
      button: true,
      excludeSemantics: true,
      onTap: _tocar,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: _tocar,
        child: AnimatedContainer(
          duration: animar ? AppTheme.dur : Duration.zero,
          curve: const Cubic(.22, .61, .36, 1),
          padding: const EdgeInsets.all(AppTheme.sp5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: novo ? context.colorAccent : context.colorBorder,
              width: novo ? 1.5 : 1,
            ),
          ),
          child: _TalvezAnimarAltura(
            animar: animar,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e != EstadoEbook.liberado && e != EstadoEbook.lido) ...[
                  EyebrowLabel(
                    novo ? CopyEbook.novoSelo : CopyEbook.eyebrow,
                    color: novo ? context.colorVerse : null,
                  ),
                  const SizedBox(height: AppTheme.sp2),
                ],
                if (novo && widget.celebrar) ...[
                  Text(
                    CopyEbook.celebracao(meta),
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 16,
                      fontStyle: FontStyle.italic,
                      color: context.colorAccentText,
                    ),
                  ),
                  const SizedBox(height: AppTheme.sp1),
                ],
                Text(
                  titulo,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    height: 1.3,
                    color: context.colorTitle,
                  ),
                ),
                if (e == EstadoEbook.bloqueado ||
                    e == EstadoEbook.progresso) ...[
                  const SizedBox(height: AppTheme.sp3),
                  _Marcas(seq: seq, meta: meta),
                ],
                if (corpo != null) ...[
                  const SizedBox(height: AppTheme.sp2),
                  Text(
                    corpo,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 14,
                      height: 1.5,
                      color: context.colorText,
                    ),
                  ),
                ],
                if (acao != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            acao,
                            style: GoogleFonts.instrumentSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.colorAccentText,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTheme.sp1),
                        Icon(Icons.chevron_right_rounded,
                            size: 20, color: context.colorAccentText),
                      ],
                    ),
                  ),
                if (novo) ...[
                  const SizedBox(height: AppTheme.sp4),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.sp4, vertical: AppTheme.sp3),
                    decoration: BoxDecoration(
                      color: context.colorAccentFill,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      CopyEbook.novoCta,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        // Creme sobre cobalt500: 6.08:1 nos dois modos.
                        color: AppColors.nightCream,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final ver = widget.onVerTodos;
    if (ver == null) return card;
    return Column(
      // stretch: o card ocupa a largura toda da área de conteúdo.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        Semantics(
          link: true,
          child: InkWell(
            onTap: ver,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp1),
                  child: Text(
                    CopyEbook.verTodos,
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
    );
  }
}

/// AnimatedSize com duração zero dispara "mutated in its own performLayout";
/// sem animação, sai da árvore.
class _TalvezAnimarAltura extends StatelessWidget {
  final bool animar;
  final Widget child;
  const _TalvezAnimarAltura({required this.animar, required this.child});

  @override
  Widget build(BuildContext context) => animar
      ? AnimatedSize(
          duration: AppTheme.dur,
          curve: const Cubic(.22, .61, .36, 1),
          alignment: Alignment.topCenter,
          child: child,
        )
      : child;
}

/// [meta] marcas e o "x de [meta]". Wrap: com fonte 2.0x o contador desce de linha
/// em vez de estourar.
class _Marcas extends StatelessWidget {
  final int seq;
  final int meta;
  const _Marcas({required this.seq, required this.meta});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < meta; i++)
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < seq ? context.colorAccent : null,
              border: Border.all(
                  color: i < seq ? context.colorAccent : context.colorBorder),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: AppTheme.sp2),
          child: Text(
            CopyEbook.contador(seq, meta),
            style: GoogleFonts.instrumentSans(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: context.colorAccentText,
            ),
          ),
        ),
      ],
    );
  }
}

/// Explicação curta de como o e-book libera.
Future<void> mostrarComoFuncionaSheet(BuildContext context, int meta) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colorSurface,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(AppTheme.radiusLg)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            AppTheme.sp6, AppTheme.sp8, AppTheme.sp6, AppTheme.sp5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                CopyEbook.sheetTitulo,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 22, color: ctx.colorTitle),
              ),
            ),
            const SizedBox(height: AppTheme.sp3),
            Text(
              CopyEbook.sheetCorpo(meta),
              style: GoogleFonts.instrumentSans(
                  fontSize: 15, height: 1.6, color: ctx.colorText),
            ),
            const SizedBox(height: AppTheme.sp6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: ctx.colorAccentText,
              ),
              child: Text(
                CopyEbook.sheetFechar,
                style: GoogleFonts.instrumentSans(
                    fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
