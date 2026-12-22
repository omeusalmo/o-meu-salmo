import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/apoio/apoio_service.dart';
import '../../core/compartilhar/enviar_para_alguem.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/colecao.dart';
import '../../data/models/salmo.dart';
import '../../data/providers/audio_provider.dart';
import '../../data/providers/favoritos_provider.dart';
import '../../data/providers/jornada_provider.dart';
import '../../data/providers/salmos_providers.dart';
import '../../data/providers/settings_provider.dart';
import '../../shared/horario.dart';
import '../../shared/widgets/audio_player_bar.dart';
import '../../shared/widgets/circle_icon_button.dart';
import '../../shared/widgets/enviar_oferta.dart';
import '../../shared/widgets/eyebrow_label.dart';
import '../../shared/widgets/error_state_view.dart';
import '../../shared/widgets/tema_chip.dart';
import '../../shared/widgets/verse_line.dart';
import 'verse_sync.dart';

class LeituraSalmoScreen extends ConsumerStatefulWidget {
  final int numero;

  const LeituraSalmoScreen({super.key, required this.numero});

  @override
  ConsumerState<LeituraSalmoScreen> createState() => _LeituraSalmoScreenState();
}

class _LeituraSalmoScreenState extends ConsumerState<LeituraSalmoScreen> {
  /// Quando a tela abriu, para medir leitura de fato no dispose.
  final _abertaEm = DateTime.now();

  /// Abaixo disto foi passagem, não leitura: alguém tocou no salmo errado e
  /// voltou. O piso evita inflar a métrica de ativação com esses casos.
  static const _segundosMinimos = 15;

  /// A narração chegou ao fim durante esta visita. Vale como leitura concluída
  /// para o gatilho de avaliação — quem ouviu o Salmo inteiro consumiu o
  /// conteúdo, mesmo sem tempo de tela.
  bool _audioConcluido = false;

  /// O Salmo pertence a Luto, Ansiedade ou Sono. Resolvido aqui, e não no
  /// dispose, porque ler o catálogo é assíncrono e o dispose não espera.
  bool _colecaoSensivel = false;

  /// "Enviar para alguém": uma tentativa por visita (e no máximo uma exibição
  /// por dia, ver [podeOferecerEnviar]).
  bool _ofertaTentada = false;
  bool _ofertaVisivel = false;
  Timer? _timerJornada;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      AnalyticsService.instance.logPsalmOpened(widget.numero);
      final doDia = await ref
          .read(jornadaProvider.notifier)
          .registrarLeitura(widget.numero);
      // Dia da Jornada cumprido: oferece depois do mesmo piso de leitura que
      // vale para psalm_read_complete, nunca na abertura da tela.
      if (doDia && mounted) {
        _timerJornada = Timer(const Duration(seconds: _segundosMinimos),
            () => _oferecerEnviar('jornada'));
      }
    });
    // O pedido de avaliação ficava aqui, num Future.delayed de 10 segundos: ele
    // aparecia no meio da leitura, inclusive na coleção de Luto. Agora nada é
    // pedido durante o conteúdo — o gatilho vive na volta à Home
    // (shared/widgets/apoio_gatilho.dart).
    _resolverColecao();
  }

  Future<void> _resolverColecao() async {
    try {
      final colecoes = await ref.read(colecoesProvider.future);
      if (!mounted) return;
      _colecaoSensivel = salmoEmColecaoSensivel(colecoes, widget.numero);
    } catch (_) {
      // Catálogo indisponível: assume sensível. Errar para o lado de não pedir
      // nada é barato; errar para o outro é pedir dinheiro a quem está de luto.
      _colecaoSensivel = true;
    }
  }

  Future<void> _oferecerEnviar(String gatilho) async {
    if (_ofertaTentada || !mounted) return;
    _ofertaTentada = true;
    if (ApoioService.instance.ebookRecemLiberado) return;
    if (!await podeOferecerEnviar() || !mounted) return;
    setState(() => _ofertaVisivel = true);
    await marcarOfertaEnviar();
    AnalyticsService.instance.logSendOfferShown(widget.numero, gatilho);
  }

  @override
  void dispose() {
    _timerJornada?.cancel();
    // psalm_opened mede intenção (dispara no primeiro frame). Este mede
    // leitura, e é o proxy honesto de ativação.
    final segundos = DateTime.now().difference(_abertaEm).inSeconds;
    final concluiu = segundos >= _segundosMinimos;
    if (concluiu) {
      AnalyticsService.instance
          .logPsalmReadComplete(widget.numero, segundos);
    }
    // Mesmo critério de psalm_read_complete, de propósito: o contador do apoio e
    // a métrica de ativação não podem divergir.
    ApoioService.instance.registrarLeitura(
      leituraConcluida: concluiu,
      audioConcluido: _audioConcluido,
      sensivel: _colecaoSensivel,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncSalmo = ref.watch(salmoDetalheProvider(widget.numero));

    // Fim da narração. Margem de dois segundos porque a posição do just_audio
    // não encosta exatamente na duração.
    ref.listen<AudioState>(audioPlayerProvider, (_, audio) {
      if (audio.duration <= Duration.zero) return;
      // Player é global: com duas leituras empilhadas, só a do salmo tocando reage.
      if (audio.numero != widget.numero) return;
      if (audio.position >= audio.duration - const Duration(seconds: 2)) {
        _audioConcluido = true;
        _oferecerEnviar('audio');
      }
    });

    return asyncSalmo.when(
      loading: () => _LoadingView(numero: widget.numero),
      error: (_, __) => _ErrorView(
        numero: widget.numero,
        onRetry: () => ref.invalidate(salmoDetalheProvider(widget.numero)),
      ),
      data: (salmo) => salmo == null
          ? _NotFoundView(numero: widget.numero)
          : _LeituraSalmoView(
              salmo: salmo,
              ofertaVisivel: _ofertaVisivel,
              onOfertaFechar: () => setState(() => _ofertaVisivel = false),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tela principal de leitura
// ─────────────────────────────────────────────────────────────────────────────

class _LeituraSalmoView extends ConsumerWidget {
  final Salmo salmo;
  final bool ofertaVisivel;
  final VoidCallback onOfertaFechar;

  const _LeituraSalmoView({
    required this.salmo,
    required this.ofertaVisivel,
    required this.onOfertaFechar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg     = context.colorBg;
    final isFav  = ref.watch(favoritosProvider).value?.contains(salmo.numero) ?? false;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              salmo: salmo,
              isFavorito: isFav,
              onFavoritoTap: () => _toggleFavorito(context, ref, isFav),
            ),
            Expanded(child: _Body(salmo: salmo)),
            if (ofertaVisivel)
              EnviarOferta(
                onFechar: onOfertaFechar,
                onEnviar: () {
                  AnalyticsService.instance.logSendOfferTapped(salmo.numero);
                  onOfertaFechar();
                  context.push('/compositor?numero=${salmo.numero}');
                },
              ),
            AudioPlayerBar(audioPath: salmo.audio),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavorito(BuildContext context, WidgetRef ref, bool atual) async {
    HapticFeedback.lightImpact();
    await ref.read(favoritosProvider.notifier).toggle(salmo.numero);
    if (!context.mounted) return;
    final msg = atual ? 'Removido dos favoritos.' : 'Guardado no seu coração.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: AppTheme.caption14(context.colorTitle),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: context.colorSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header — volta, enviar, favoritar
// ─────────────────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final Salmo salmo;
  final bool isFavorito;
  final VoidCallback onFavoritoTap;

  const _Header({
    required this.salmo,
    required this.isFavorito,
    required this.onFavoritoTap,
  });

  @override
  Widget build(BuildContext context) {
    final border = context.colorBorder;
    final muted  = context.colorText;
    final accent = context.colorAccent;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.sp3, AppTheme.sp1 + 2, AppTheme.sp3, AppTheme.sp3,
      ),
      child: Row(
        children: [
          CircleIconButton(
            onTap: () => context.popOrGo('/salmos'),
            semanticsLabel: 'Voltar',
            child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: muted),
          ),
          const Spacer(),
          CircleIconButton(
            onTap: () => context.push('/compositor?numero=${salmo.numero}'),
            semanticsLabel: 'Enviar salmo',
            child: Icon(Icons.ios_share_rounded, size: 18, color: muted),
          ),
          const SizedBox(width: AppTheme.sp2),
          CircleIconButton(
            onTap: onFavoritoTap,
            semanticsLabel: isFavorito ? 'Remover dos favoritos' : 'Guardar nos favoritos',
            child: AnimatedSwitcher(
              duration: AppTheme.durFast,
              child: Icon(
                isFavorito ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(isFavorito),
                size: 18,
                color: isFavorito ? accent : muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Corpo — eyebrow, título hero, versículos, reflexão
// ─────────────────────────────────────────────────────────────────────────────

class _Body extends ConsumerStatefulWidget {
  final Salmo salmo;

  const _Body({required this.salmo});

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _revealed = false;

  void _reveal() {
    HapticFeedback.mediumImpact();
    setState(() => _revealed = true);
  }

  @override
  Widget build(BuildContext context) {
    final accent  = context.colorAccent;
    final title   = context.colorTitle;
    final border  = context.colorBorder;
    final text    = context.colorText;

    final salmo = widget.salmo;
    final liberadas = ref.watch(unlockedPsalmsProvider);
    final unlocked = liberadas.value?.contains(salmo.numero) ?? false;
    // Enquanto o set carrega (abertura, virada do dia), não se sabe se está
    // trancada: mostrar o cadeado piscaria na cara de quem veio pelo aviso.
    final decidindo = !unlocked && liberadas.isLoading;
    final hasReflexao = salmo.reflexao?.isNotEmpty == true;

    // Karaokê da narração: enquanto o áudio toca, o versículo ativo
    // (estimado pela posição) recebe o destaque âmbar. O select limita o
    // rebuild ao momento em que o índice muda, não a cada tick de posição.
    final versoAtivo = ref.watch(
      audioPlayerProvider.select((audio) {
        final narrando = audio.isPlaying &&
            audio.isAvailable &&
            audio.duration > Duration.zero;
        if (!narrando) return 0;
        return activeVerseIndex(
          position: audio.position,
          duration: audio.duration,
          versiculos: salmo.versiculos,
        );
      }),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.sp5, AppTheme.sp4 + 2, AppTheme.sp5, AppTheme.sp8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Título hero
          RichText(
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              style: GoogleFonts.playfairDisplay(
                fontSize: 52,
                fontWeight: FontWeight.w400,
                color: title,
                height: 0.88,
                letterSpacing: -1.3,
              ),
              children: [
                const TextSpan(text: 'Salmo '),
                TextSpan(
                  text: '${salmo.numero}',
                  // Herda os 52px Playfair w400 do pai: cumpre as quatro
                  // condições da regra de display do DS, então colorAccent
                  // aqui é proposital. Não "corrija" para o acento de texto.
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),

          // Subtítulo
          if (salmo.titulo.isNotEmpty) ...[
            const SizedBox(height: AppTheme.sp2),
            Text(
              salmo.titulo,
              style: GoogleFonts.instrumentSans(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: text,
                letterSpacing: 0.2,
              ),
            ),
          ],

          if (salmo.temas.isNotEmpty) ...[
            const SizedBox(height: AppTheme.sp3),
            // Emoções da curadoria — reforça o sentimento do Salmo.
            TemaChips(salmo.temas, max: 3),
          ],

          const SizedBox(height: AppTheme.sp6),

          // Versículos — destaque acompanha a narração quando tocando
          ...salmo.versiculos.asMap().entries.map(
            (e) => VerseLine(
              numero: e.key + 1,
              texto: e.value,
              destaque: e.key == versoAtivo,
            ),
          ),

          // Reflexão
          if (hasReflexao && !decidindo) ...[
            const SizedBox(height: AppTheme.sp8),
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: border, width: 0.5)),
              ),
              padding: const EdgeInsets.only(top: AppTheme.sp6),
              child: unlocked
                  ? _UnlockedReflexao(
                      salmo: salmo,
                      revealed: _revealed,
                      onReveal: _reveal,
                    )
                  : _LockedReflexao(),
            ),
          ],

          _Amanha(numero: salmo.numero),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Fim da leitura do Salmo do dia — o que vem amanhã
// ─────────────────────────────────────────────────────────────────────────────

class _Amanha extends ConsumerWidget {
  final int numero;

  const _Amanha({required this.numero});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doDia = ref.watch(salmoDoDialProvider).value?.numero == numero ||
        ref.watch(diaEspecialProvider)?.salmo == numero;
    if (!doDia) {
      return const SizedBox.shrink();
    }
    final amanha = ref.watch(salmoDeAmanhaProvider).value;
    if (amanha == null) return const SizedBox.shrink();
    final aviso = ref.watch(notificationSettingsProvider);
    // Ligado no app não basta: sem permissão ou com o canal desligado nada
    // chega, e prometer o horário seria falso.
    final liberado = ref.watch(avisosLiberadosProvider).value ?? false;
    final hora = aviso.enabled && liberado
        ? ' às ${formatarHora(aviso.hour, aviso.minute)}'
        : '';

    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.sp8),
      child: Text(
        'Amanhã: Salmo ${amanha.numero}$hora',
        style: GoogleFonts.playfairDisplay(
          fontSize: 17,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w400,
          color: context.colorTitle,
          height: 1.5,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Estado bloqueado — reflexão ainda não disponível
// ─────────────────────────────────────────────────────────────────────────────

class _LockedReflexao extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = context.colorText;
    final hoje = ref.watch(salmoDoDialProvider).value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EyebrowLabel('Reflexão'),
        const SizedBox(height: AppTheme.sp4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 15,
              color: muted,
            ),
            const SizedBox(width: AppTheme.sp2),
            Expanded(
              child: Text(
                'Esta reflexão se abre quando este for o seu Salmo do dia. A de hoje já está aberta para você.',
                style: GoogleFonts.instrumentSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: muted,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sp4),
        TextButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            // Troca a tela em vez de empilhar: o player de áudio é um só, e
            // voltar para a anterior mostraria o áudio da outra.
            if (hoje == null) return context.go('/home');
            context.pushReplacement('/salmos/${hoje.numero}');
          },
          style: TextButton.styleFrom(
            // Rótulo de 14px: acento de texto. Com o de preenchimento dava
            // ~4.2:1 no escuro.
            foregroundColor: context.colorAccentText,
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            alignment: Alignment.centerLeft,
          ),
          child: Text(
            'Ler o Salmo de hoje',
            style: AppTheme.emphasis14(context.colorAccentText),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Estado desbloqueado — botão de revelar + conteúdo animado
// ─────────────────────────────────────────────────────────────────────────────

class _UnlockedReflexao extends StatelessWidget {
  final Salmo salmo;
  final bool revealed;
  final VoidCallback onReveal;

  const _UnlockedReflexao({
    required this.salmo,
    required this.revealed,
    required this.onReveal,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.colorAccent;
    final text   = context.colorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EyebrowLabel('Reflexão'),
        const SizedBox(height: AppTheme.sp4),

        AnimatedCrossFade(
          duration: const Duration(milliseconds: 480),
          crossFadeState: revealed
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstCurve: Curves.easeOut,
          secondCurve: Curves.easeOut,
          sizeCurve: Curves.easeOutCubic,
          firstChild: _RevealButton(onTap: onReveal, accent: accent),
          secondChild: _ReflexaoContent(salmo: salmo, text: text, accent: accent),
        ),
      ],
    );
  }
}

class _RevealButton extends StatelessWidget {
  final VoidCallback onTap;
  final Color accent;

  const _RevealButton({
    required this.onTap,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ler a reflexão deste Salmo',
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: AppTheme.sp3 + 4),
          decoration: BoxDecoration(
            color: accent.withAlpha(22),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: accent.withAlpha(160), width: 1.0),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Conteúdo em cima do tinte de acento: precisa do acento de
                // texto, senão dá 3.92:1 no escuro.
                Icon(Icons.auto_stories_outlined,
                    size: 16, color: context.colorAccentText),
                const SizedBox(width: AppTheme.sp2),
                Text(
                  'Ler a reflexão',
                  style:
                      AppTheme.emphasisTracked15(context.colorAccentText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReflexaoContent extends StatelessWidget {
  final Salmo salmo;
  final Color text;
  final Color accent;

  const _ReflexaoContent({
    required this.salmo,
    required this.text,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          salmo.reflexao!,
          style: GoogleFonts.instrumentSans(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: text,
            height: 1.65,
          ),
        ),
        if (salmo.reflexaoPergunta?.isNotEmpty == true) ...[
          const SizedBox(height: AppTheme.sp4),
          Text(
            salmo.reflexaoPergunta!,
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w400,
              // 17px não alcança o piso de 28px da regra de display, então
              // vale a regra de texto: acento de texto.
              color: context.colorAccentText,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Estados de carregamento / erro / não encontrado
// ─────────────────────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  final int numero;
  const _LoadingView({required this.numero});

  @override
  Widget build(BuildContext context) {
    final bg      = context.colorBg;
    final accent  = context.colorAccent;

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: CircularProgressIndicator(
          color: accent,
          strokeWidth: 1.5,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final int numero;
  final VoidCallback onRetry;
  const _ErrorView({required this.numero, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colorBg,
      body: SafeArea(
        child: Column(
          children: [
            const _BackBar(),
            Expanded(
              child: ErrorStateView(
                titulo: 'Não consegui carregar este Salmo',
                mensagem: 'Verifique sua conexão e tente de novo.',
                acaoLabel: 'Tentar de novo',
                onAcao: onRetry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFoundView extends StatelessWidget {
  final int numero;
  const _NotFoundView({required this.numero});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colorBg,
      body: SafeArea(
        child: Column(
          children: [
            const _BackBar(),
            Expanded(
              child: ErrorStateView(
                titulo: 'Salmo $numero não encontrado',
                mensagem: 'Ele pode não existir nesta edição.',
                icon: Icons.menu_book_outlined,
                acaoLabel: 'Ver todos os salmos',
                onAcao: () => context.go('/salmos'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) {
    final muted  = context.colorText;
    final border = context.colorBorder;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.sp3, AppTheme.sp1 + 2, AppTheme.sp3, AppTheme.sp3,
      ),
      child: Row(
        children: [
          CircleIconButton(
            onTap: () => context.popOrGo('/salmos'),
            semanticsLabel: 'Voltar',
            child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: muted),
          ),
        ],
      ),
    );
  }
}
