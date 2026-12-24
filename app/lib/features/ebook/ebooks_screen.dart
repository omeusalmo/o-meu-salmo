import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/apoio/compra_service.dart';
import '../../core/constants/copy_ebook.dart';
import '../../core/entitlements/entitlements.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/jornada.dart';
import '../../data/providers/ebook_provider.dart';
import '../../data/providers/jornada_provider.dart';
import '../../data/providers/salmos_providers.dart';
import '../../shared/widgets/circle_icon_button.dart';

/// Fábrica da compra de e-book. Trocável em teste.
final compraEbookProvider =
    Provider<CompraApoio Function()>((_) => CompraApoioPlay.new);

/// E-books pagos que a loja devolveu. Produto inativo no Console não volta:
/// é o toggle, o app só mostra o que a loja vende. Loja fora do ar = lista
/// vazia = nenhum pago aparece.
final ebooksLojaProvider = FutureProvider.autoDispose<List<ProdutoApoio>>((ref) async {
  final compra = ref.read(compraEbookProvider)();
  try {
    return await compra.produtosEbook();
  } catch (_) {
    return const [];
  }
  // Sem dispose de propósito: só consultou o catálogo, e dispose() solta a
  // compra em curso do processo.
});

/// Biblioteca: Luto aberto, grátis com progresso, pagos com preço da loja.
class EbooksScreen extends ConsumerWidget {
  const EbooksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liberados = ref.watch(entitlementsProvider).valueOrNull ?? {};
    final loja = ref.watch(ebooksLojaProvider).valueOrNull ?? const [];
    final j = ref.watch(jornadaProvider).valueOrNull ?? jornadaVazia;
    final seq = sequenciaEfetiva(j, ref.watch(diaCivilProvider));

    // Três grupos, como Kindle e Apple Books: o que já é seu, o que libera
    // lendo e o que está à venda. Luto é aberto a todos, então já nasce na
    // biblioteca.
    final minha = <Widget>[], liberar = <Widget>[], venda = <Widget>[];
    Widget item(Ebook e, bool liberado, ProdutoApoio? produto) => Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.sp3),
          child: _ItemEbook(
              ebook: e, liberado: liberado, sequencia: seq, produto: produto),
        );
    // Mais perto de liberar primeiro (7 dias antes de 14).
    final ordenados = [...catalogoEbooks]..sort((a, b) =>
        (a.diasParaLiberar ?? 999).compareTo(b.diasParaLiberar ?? 999));
    for (final e in ordenados) {
      final produto = loja.where((p) => p.id == e.productId).firstOrNull;
      final liberado = ebookAberto(e) || liberados.contains(e.id);
      final pago = e.productId != null;
      // Pago que a loja não devolveu e a pessoa não comprou: não aparece.
      if (pago && !liberado && produto == null) continue;
      (liberado ? minha : pago ? venda : liberar)
          .add(item(e, liberado, produto));
    }
    final temPago = venda.isNotEmpty;
    // Só Luto na biblioteca: diz onde os próximos vão ficar.
    final soLuto = minha.length == 1;

    return Scaffold(
      backgroundColor: context.colorBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppTheme.sp5, AppTheme.sp2, AppTheme.sp5, AppTheme.sp10),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: CircleIconButton(
                size: 48,
                onTap: () => context.popOrGo('/'),
                semanticsLabel: CopyEbook.voltar,
                child: Icon(Icons.arrow_back_rounded,
                    size: 20, color: context.colorText),
              ),
            ),
            const SizedBox(height: AppTheme.sp4),
            Semantics(
              header: true,
              child: Text(CopyEbook.biblioteca,
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 32, height: 1.1, color: context.colorTitle)),
            ),
            const SizedBox(height: AppTheme.sp2),
            Text(CopyEbook.bibliotecaIntro,
                style: GoogleFonts.instrumentSans(
                    fontSize: 15, height: 1.5, color: context.colorText)),
            const SizedBox(height: AppTheme.sp6),
            const _Secao(CopyEbook.secaoSua),
            ...minha,
            if (soLuto)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTheme.sp3),
                child: Text(CopyEbook.secaoSuaVazia,
                    style: GoogleFonts.instrumentSans(
                        fontSize: 14, height: 1.5, color: context.colorMuted)),
              ),
            if (liberar.isNotEmpty) ...[
              const _Secao(CopyEbook.secaoLiberar, topo: true),
              ...liberar,
            ],
            if (venda.isNotEmpty) ...[
              const _Secao(CopyEbook.secaoLoja, topo: true),
              ...venda,
            ],
            if (temPago)
              Padding(
                padding: const EdgeInsets.only(top: AppTheme.sp2),
                child: Text(CopyEbook.apoioLibera,
                    style: GoogleFonts.instrumentSans(
                        fontSize: 14, height: 1.5, color: context.colorMuted)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Título de seção da biblioteca. Cabeçalho para leitor de tela navegar por ele.
class _Secao extends StatelessWidget {
  final String texto;
  final bool topo;
  const _Secao(this.texto, {this.topo = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
            top: topo ? AppTheme.sp6 : 0, bottom: AppTheme.sp3),
        child: Semantics(
          header: true,
          child: Text(texto,
              style: GoogleFonts.playfairDisplay(
                  fontSize: 20, height: 1.3, color: context.colorTitle)),
        ),
      );
}

class _ItemEbook extends ConsumerStatefulWidget {
  final Ebook ebook;
  final bool liberado;
  final int sequencia;
  final ProdutoApoio? produto;

  const _ItemEbook({
    required this.ebook,
    required this.liberado,
    required this.sequencia,
    required this.produto,
  });

  @override
  ConsumerState<_ItemEbook> createState() => _ItemEbookState();
}

class _ItemEbookState extends ConsumerState<_ItemEbook> {
  bool _comprando = false;

  Ebook get e => widget.ebook;

  void _ler(EbookProgresso prog) {
    context.push(
        '/ebook/${e.id}?origem=${prog.aberto ? 'card_continuar' : 'biblioteca'}');
  }

  Future<void> _comprar() async {
    final p = widget.produto;
    if (p == null || _comprando) return;
    setState(() => _comprando = true);
    AnalyticsService.instance.logEbookPurchaseStart(e.id, p.precoBruto);
    final compra = ref.read(compraEbookProvider)();
    ResultadoCompra r;
    try {
      r = await compra.comprar(p);
    } catch (_) {
      r = const ResultadoCompra(ResultadoApoio.erroIndeterminado);
    } finally {
      compra.dispose();
    }
    if (!mounted) return;
    setState(() => _comprando = false);
    final msg = switch (r.resultado) {
      ResultadoApoio.concluido => CopyEbook.compraOk,
      ResultadoApoio.cancelado => null,
      _ => CopyEbook.compraErro,
    };
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(msg, style: AppTheme.caption14(context.colorTitle)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: context.colorSurface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final prog = ref.watch(ebookProgressoProvider(e.id)).valueOrNull ??
        (aberto: false, diasLidos: <int>{});
    final lidos = prog.diasLidos.length;
    final pago = e.productId != null;
    final String estado;
    if (!widget.liberado) {
      estado = pago
          ? (widget.produto?.precoFormatado ?? '')
          : CopyEbook.liberaEm(e.diasParaLiberar!);
    } else if (ebookAberto(e)) {
      estado = CopyEbook.abertoParaTodos;
    } else if (pago) {
      estado = CopyEbook.comprado;
    } else {
      estado = '';
    }
    final progresso = widget.liberado && prog.aberto
        ? CopyEbook.progresso(lidos, e.totalDias)
        : null;
    final String? acao = widget.liberado
        ? (!prog.aberto
            ? CopyEbook.ler
            : lidos >= e.totalDias
                ? CopyEbook.reler
                : CopyEbook.continuarNoDia(
                    proximoDia(prog.diasLidos, totalDias: e.totalDias)))
        : null;
    final bloqueadoGratis = !widget.liberado && !pago;

    final rotulo = [
      'E-book',
      e.titulo,
      if (estado.isNotEmpty) estado,
      if (bloqueadoGratis)
        CopyEbook.contador(
            widget.sequencia.clamp(0, e.diasParaLiberar!), e.diasParaLiberar!),
      if (progresso != null) progresso,
    ].join('. ');

    // Com ação, a linha de 48dp já centraliza o texto: sem padding extra embaixo.
    final conteudo = Padding(
      padding: EdgeInsets.fromLTRB(AppTheme.sp4, AppTheme.sp4, AppTheme.sp4,
          acao != null ? 0 : AppTheme.sp4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              child: Image.asset(e.capa,
                  width: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(width: 64)),
            ),
          ),
          const SizedBox(width: AppTheme.sp4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.titulo,
                    style: GoogleFonts.playfairDisplay(
                        fontSize: 18, height: 1.3, color: context.colorTitle)),
                const SizedBox(height: AppTheme.sp1),
                Text(e.subtitulo,
                    style: GoogleFonts.instrumentSans(
                        fontSize: 14, height: 1.5, color: context.colorText)),
                if (bloqueadoGratis || (widget.liberado && estado.isNotEmpty) ||
                    progresso != null) ...[
                  const SizedBox(height: AppTheme.sp2),
                  Wrap(
                    spacing: AppTheme.sp3,
                    children: [
                      if (estado.isNotEmpty && widget.liberado)
                        _Meta(estado),
                      if (bloqueadoGratis) ...[
                        _Meta(estado),
                        _Meta(CopyEbook.contador(
                            widget.sequencia.clamp(0, e.diasParaLiberar!),
                            e.diasParaLiberar!)),
                      ],
                      if (progresso != null) _Meta(progresso),
                    ],
                  ),
                ],
                if (acao != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(acao,
                          style: GoogleFonts.instrumentSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.colorAccentText)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final decoracao = BoxDecoration(
      color: context.colorSurface,
      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      border: Border.all(color: context.colorBorder),
    );

    // Pago à venda: o card não abre; o botão compra.
    if (!widget.liberado && pago) {
      return Container(
        decoration: decoracao,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
                label: rotulo, container: true, excludeSemantics: true,
                child: conteudo),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppTheme.sp4, 0, AppTheme.sp4, AppTheme.sp4),
              child: _BotaoCompra(
                texto: CopyEbook.precoCta(widget.produto!.precoFormatado),
                carregando: _comprando,
                onTap: _comprar,
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label: '$rotulo${acao == null ? '' : '. $acao'}',
      button: widget.liberado,
      excludeSemantics: true,
      onTap: widget.liberado ? () => _ler(prog) : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          onTap: widget.liberado ? () => _ler(prog) : null,
          child: Ink(decoration: decoracao, child: conteudo),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final String texto;
  const _Meta(this.texto);

  @override
  Widget build(BuildContext context) => Text(texto,
      style: GoogleFonts.instrumentSans(
          fontSize: 13, fontWeight: FontWeight.w500, color: context.colorAccentText));
}

class _BotaoCompra extends StatelessWidget {
  final String texto;
  final bool carregando;
  final VoidCallback onTap;
  const _BotaoCompra(
      {required this.texto, required this.carregando, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: !carregando,
        child: Material(
          color: context.colorAccentFill,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            onTap: carregando ? null : onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.sp4, vertical: AppTheme.sp3),
              child: carregando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 1.5, color: AppColors.nightCream))
                  : Text(texto,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.instrumentSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.nightCream)),
            ),
          ),
        ),
      );
}
