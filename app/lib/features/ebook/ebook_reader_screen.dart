import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/copy_ebook.dart';
import '../../core/entitlements/entitlements.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/ebook_provider.dart';
import '../../shared/widgets/circle_icon_button.dart';
import '../../shared/widgets/eyebrow_label.dart';
import 'ebook_parser.dart';

/// Leitor nativo: uma página por `##`, texto que reflui com a fonte do sistema
/// e segue o tema. Um dia conta como lido quando a pessoa chega ao fim dele
/// (página que cabe inteira na tela conta ao abrir).
class EbookReaderScreen extends ConsumerStatefulWidget {
  final String id;

  /// card_novo | card_continuar | card_reler | link (analytics).
  final String origem;

  const EbookReaderScreen({super.key, required this.id, required this.origem});

  @override
  ConsumerState<EbookReaderScreen> createState() => _EbookReaderScreenState();
}

class _EbookReaderScreenState extends ConsumerState<EbookReaderScreen> {
  int? _pagina;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Tudo de `ref` antes do primeiro await: a pessoa pode sair da tela
      // enquanto o disco responde.
      final ents = ref.read(entitlementsProvider.future);
      final n = ref.read(ebookProgressoProvider(widget.id).notifier);
      final prog = ref.read(ebookProgressoProvider(widget.id).future);
      final e = ebookPorId(widget.id);
      if (e == null || !(ebookAberto(e) || (await ents).contains(widget.id))) {
        return;
      }
      AnalyticsService.instance.logEbookOpened(widget.id, widget.origem,
          primeira: !(await prog).aberto);
      await n.marcarAberto();
    });
  }

  /// "Continuar" abre no primeiro dia não lido; o resto, no começo.
  int _inicial(List<List<Bloco>> pags, EbookProgresso prog) {
    if (widget.origem != 'card_continuar') return 0;
    final total = ebookPorId(widget.id)?.totalDias ?? 7;
    final i = pags.indexWhere(
        (p) => diaDa(p) == proximoDia(prog.diasLidos, totalDias: total));
    return i < 0 ? 0 : i;
  }

  void _talvezMarcarLido(ScrollMetrics m, int? dia) {
    if (dia != null && m.extentAfter < 80) {
      ref.read(ebookProgressoProvider(widget.id).notifier).marcarDiaLido(dia);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ebook = ebookPorId(widget.id);
    final liberados = ref.watch(entitlementsProvider).valueOrNull;
    final prog = ref.watch(ebookProgressoProvider(widget.id)).valueOrNull;
    final asset = ebook?.asset;
    final paginas = asset == null ? null : ref.watch(ebookPaginasProvider(asset));
    final pags = paginas?.valueOrNull;
    // Asset que não carrega (ex.: build sem o conteúdo pago): mensagem, nunca
    // tela vermelha.
    final indisponivel = ebook == null || (paginas?.hasError ?? false);

    final Widget corpo;
    if (indisponivel ||
        (liberados != null &&
            !ebookAberto(ebook) &&
            !liberados.contains(widget.id))) {
      corpo = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.sp6),
          child: Text(indisponivel ? CopyEbook.indisponivel : CopyEbook.naoLiberado,
              textAlign: TextAlign.center,
              style: GoogleFonts.instrumentSans(
                  fontSize: 16, color: context.colorText)),
        ),
      );
    } else if (pags == null || prog == null || liberados == null) {
      corpo = Center(
        child: CircularProgressIndicator(
            color: context.colorAccent, strokeWidth: 1.5),
      );
    } else {
      final p = _pagina ??= _inicial(pags, prog);
      final pagina = pags[p];
      final dia = diaDa(pagina);
      corpo = NotificationListener<Notification>(
        onNotification: (n) {
          if (n is ScrollMetricsNotification) _talvezMarcarLido(n.metrics, dia);
          if (n is ScrollUpdateNotification) _talvezMarcarLido(n.metrics, dia);
          return false;
        },
        child: SingleChildScrollView(
          key: ValueKey(p),
          padding: const EdgeInsets.fromLTRB(
              AppTheme.sp5, AppTheme.sp4, AppTheme.sp5, AppTheme.sp10),
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppConstants.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final b in pagina) _BlocoView(b),
                  const SizedBox(height: AppTheme.sp8),
                  _Navegacao(
                    temAnterior: p > 0,
                    temProximo: p < pags.length - 1,
                    irPara: (i) => setState(() => _pagina = p + i),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.colorBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppTheme.sp4, AppTheme.sp2, AppTheme.sp2, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    size: 48,
                    onTap: () => context.popOrGo('/'),
                    semanticsLabel: CopyEbook.voltar,
                    child: Icon(Icons.arrow_back_ios_new_rounded,
                        size: 18, color: context.colorMuted),
                  ),
                  const Spacer(),
                  if (pags != null && prog != null && _pagina != null)
                    TextButton.icon(
                      onPressed: () => _sumario(pags, prog.diasLidos),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: context.colorAccentText,
                      ),
                      icon: const Icon(Icons.list_rounded, size: 20),
                      label: Text(CopyEbook.sumario,
                          style: GoogleFonts.instrumentSans(
                              fontSize: 14, fontWeight: FontWeight.w500)),
                    ),
                ],
              ),
            ),
            Expanded(child: corpo),
          ],
        ),
      ),
    );
  }

  void _sumario(List<List<Bloco>> pags, Set<int> lidos) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colorSurface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppTheme.radiusLg)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: AppTheme.sp5),
          children: [
            for (var i = 0; i < pags.length; i++)
              _ItemSumario(
                titulo: tituloDa(pags[i]),
                atual: i == _pagina,
                lido: lidos.contains(diaDa(pags[i])),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _pagina = i);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ItemSumario extends StatelessWidget {
  final String titulo;
  final bool atual;
  final bool lido;
  final VoidCallback onTap;
  const _ItemSumario({
    required this.titulo,
    required this.atual,
    required this.lido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: atual,
      label: lido ? '$titulo, lido' : titulo,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.sp6, vertical: AppTheme.sp2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 15,
                      fontWeight: atual ? FontWeight.w500 : FontWeight.w400,
                      color:
                          atual ? context.colorAccentText : context.colorTitle,
                    ),
                  ),
                ),
                if (lido)
                  Icon(Icons.check_rounded,
                      size: 18, color: context.colorAccentText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Navegacao extends StatelessWidget {
  final bool temAnterior;
  final bool temProximo;
  final void Function(int delta) irPara;
  const _Navegacao({
    required this.temAnterior,
    required this.temProximo,
    required this.irPara,
  });

  @override
  Widget build(BuildContext context) {
    final estilo =
        GoogleFonts.instrumentSans(fontSize: 15, fontWeight: FontWeight.w500);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: AppTheme.sp3,
      runSpacing: AppTheme.sp3,
      children: [
        if (temAnterior)
          TextButton(
            onPressed: () => irPara(-1),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: context.colorAccentText,
            ),
            child: Text(CopyEbook.anterior, style: estilo),
          ),
        if (temProximo)
          FilledButton(
            onPressed: () => irPara(1),
            style: FilledButton.styleFrom(
              minimumSize: const Size(120, 48),
              backgroundColor: context.colorAccentFill,
              // Creme sobre cobalt500: 6.08:1 nos dois modos.
              foregroundColor: AppColors.nightCream,
              shape: const StadiumBorder(),
            ),
            child: Text(CopyEbook.proximo, style: estilo),
          ),
      ],
    );
  }
}

class _BlocoView extends StatelessWidget {
  final Bloco b;
  const _BlocoView(this.b);

  @override
  Widget build(BuildContext context) {
    final texto = context.colorText;
    switch (b.tipo) {
      case TipoBloco.h1:
        return Semantics(
          header: true,
          child: Text(b.texto,
              style: GoogleFonts.playfairDisplay(
                  fontSize: 30, height: 1.25, color: context.colorTitle)),
        );
      case TipoBloco.h2:
        return Padding(
          padding:
              const EdgeInsets.only(top: AppTheme.sp6, bottom: AppTheme.sp4),
          child: Semantics(
            header: true,
            child: Text(b.texto,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 25, height: 1.3, color: context.colorTitle)),
          ),
        );
      case TipoBloco.h3:
        return Padding(
          padding:
              const EdgeInsets.only(top: AppTheme.sp6, bottom: AppTheme.sp2),
          child: Semantics(header: true, child: EyebrowLabel(b.texto)),
        );
      case TipoBloco.verso:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.sp2),
          child: Text(b.texto,
              style: GoogleFonts.cormorant(
                  fontSize: 21,
                  height: 1.45,
                  fontStyle: FontStyle.italic,
                  color: context.colorVerse)),
        );
      case TipoBloco.ref:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.sp3),
          child: Text(b.texto,
              style: GoogleFonts.instrumentSans(
                  fontSize: 13, color: context.colorMuted)),
        );
      case TipoBloco.item:
        return Padding(
          padding:
              const EdgeInsets.only(left: AppTheme.sp2, bottom: AppTheme.sp2),
          child: _Rico(b.texto, cor: texto),
        );
      case TipoBloco.p:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.sp4),
          child: _Rico(b.texto, cor: texto),
        );
    }
  }
}

/// Parágrafo com `*itálico*` e `**negrito**` (negrito = peso 500, o maior da
/// Instrument Sans empacotada).
class _Rico extends StatelessWidget {
  final String s;
  final Color cor;
  const _Rico(this.s, {required this.cor});

  @override
  Widget build(BuildContext context) {
    final base =
        GoogleFonts.instrumentSans(fontSize: 16, height: 1.65, color: cor);
    return Text.rich(
      TextSpan(children: [
        for (final t in trechos(s))
          TextSpan(
            text: t.texto,
            style: t.negrito
                ? base.copyWith(
                    fontWeight: FontWeight.w500, color: context.colorTitle)
                : t.italico
                    ? GoogleFonts.instrumentSans(
                        fontSize: 16,
                        height: 1.65,
                        color: cor,
                        fontStyle: FontStyle.italic)
                    : null,
          ),
      ]),
      style: base,
    );
  }
}
