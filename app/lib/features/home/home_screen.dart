import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/apoio/apoio_service.dart';
import '../../core/ebooks_gate.dart';
import '../../core/entitlements/entitlements.dart';
import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/dia_especial.dart';
import '../../data/jornada.dart';
import '../../data/models/salmo.dart';
import '../../data/providers/ebook_provider.dart';
import '../../data/providers/jornada_provider.dart';
import '../../data/providers/onboarding_provider.dart';
import '../../data/providers/salmos_providers.dart';
import '../../shared/widgets/apoio_card.dart';
import '../../shared/widgets/apoio_gatilho.dart';
import '../../shared/widgets/ebook_card.dart';
import '../../shared/widgets/staggered_entrance.dart';
import '../../shared/widgets/error_state_view.dart';
import '../../shared/widgets/tema_chip.dart';
import '../../shared/widgets/word_reveal_text.dart';
import 'dia_especial_arte.dart';

/// O card discreto de apoio deve aparecer nesta Home?
///
/// Provider, e não estado local, para o X poder invalidar de fora
/// (`ref.invalidate`) sem a Home precisar conhecer a regra.
final mostrarCardApoioProvider =
    FutureProvider<bool>((ref) => ApoioService.instance.mostrarCard());

/// Relógio da data na Home; testes fixam para o golden não mudar todo dia.
@visibleForTesting
DateTime Function() agoraHome = DateTime.now;

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // No dia especial a Home espera o salmo especial: sem piscar o normal.
    final esp = ref.watch(diaEspecialProvider);
    final especial = esp == null
        ? const AsyncData<Salmo?>(null)
        : ref.watch(salmoEspecialProvider);
    // `!hasValue`: na virada do dia o hero atual fica até o novo chegar.
    final asyncSalmo = especial.isLoading && !especial.hasValue
        ? const AsyncLoading<Salmo?>()
        : ref.watch(salmoDoDialProvider);
    final bg = context.colorBg;

    return Scaffold(
      backgroundColor: bg,
      // O gatilho de avaliação e de apoio mora aqui: fora do AnimatedSwitcher,
      // para sobreviver à troca entre carregando/erro/conteúdo, e dentro da Home,
      // que é a única tela onde interromper alguém é aceitável.
      body: ApoioGatilho(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity:
                  CurvedAnimation(parent: animation, curve: Curves.easeOut),
              child: child,
            ),
            child: asyncSalmo.when(
              loading: () => Center(
                key: const ValueKey('loading'),
                child: CircularProgressIndicator(
                  color: context.colorAccent,
                  strokeWidth: 1.5,
                ),
              ),
              error: (_, __) => _ErrorView(
                key: const ValueKey('error'),
                onRetry: () {
                  ref.invalidate(salmoDoDialProvider);
                  ref.invalidate(salmoEspecialProvider);
                },
              ),
              data: (salmo) => salmo == null
                  ? _EmptyView(
                      key: const ValueKey('empty'),
                      onRetry: () => ref.invalidate(salmoDoDialProvider),
                    )
                  : _HomeContent(
                      key: ValueKey('data-${salmo.numero}'),
                      salmo: salmo,
                      dia: especial.valueOrNull == null ? null : esp,
                      salmoEspecial: especial.valueOrNull,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Conteúdo principal
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Conteúdo principal: hero "página de livro" + folha tonal até o fim da tela
// ─────────────────────────────────────────────────────────────────────────────

class _HomeContent extends ConsumerWidget {
  final Salmo salmo;

  /// Dia especial de hoje e o seu salmo; ambos null num dia normal.
  final DiaEspecial? dia;
  final Salmo? salmoEspecial;
  const _HomeContent({
    super.key,
    required this.salmo,
    this.dia,
    this.salmoEspecial,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esp = dia;
    // No dia especial o hero mostra o salmo especial; o pessoal segue intacto.
    final mostrado = esp == null ? salmo : salmoEspecial!;
    final aurora = esp?.visual == VisualEspecial.aurora;
    // Leu hoje? A leitura grava a Jornada (jornadaProvider), que atualiza a Home
    // sozinha ao voltar. A contagem só vira recompensa depois de ler.
    final j = ref.watch(jornadaProvider).valueOrNull;
    final hoje = ref.watch(diaCivilProvider);
    final leuHoje = j != null && j.ultimoDia == hoje;
    final seguidos = leuHoje ? j.dias : 0;

    // Brilho cobalto no topo, atrás do hero (nunca em texto).
    final glow =
        AppColors.cobalt500.withValues(alpha: context.isDark ? .22 : .12);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: aurora
                  // Manhã: o hero nasce do tom da folha e clareia.
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: context.isDark
                          ? const [Color(0xFF0B1030), Color(0xFF080B1C)]
                          : const [Color(0xFFE1E6FC), Color(0xFFF5F7FE)],
                      stops: const [0, .55],
                    )
                  : RadialGradient(
                      center: Alignment.topCenter,
                      radius: 1.3,
                      colors: [glow, glow.withValues(alpha: 0)],
                      stops: const [0, .72],
                    ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (esp != null)
                  Positioned.fill(
                    // A luz da aurora passa por baixo da folha tonal.
                    bottom: aurora ? -kAuroraSobra : 0,
                    child: RepaintBoundary(
                        child: DiaEspecialArte(visual: esp.visual)),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppTheme.sp5,
                    AppTheme.sp2,
                    AppTheme.sp5,
                    // A luz da aurora vive abaixo do botão.
                    aurora ? 112 : AppTheme.sp10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StaggeredEntrance(index: 0, child: _HomeHeader()),
                      const SizedBox(height: AppTheme.sp4),
                      StaggeredEntrance(
                        index: 1,
                        child: _PsalmHero(
                            salmo: mostrado, seguidos: seguidos, dia: esp),
                      ),
                      if (mostrado.versiculos.isNotEmpty)
                        StaggeredEntrance(
                          index: 2,
                          child: _AnchorVerse(
                            texto: mostrado.versiculos[esp != null &&
                                    esp.versiculo < mostrado.versiculos.length
                                ? esp.versiculo
                                : 0],
                            dia: esp,
                          ),
                        ),
                      StaggeredEntrance(
                        index: 3,
                        child: _PrimaryButton(
                          // Dia especial: sempre convite, nunca "Reler".
                          label: leuHoje && esp == null
                              ? 'Reler o salmo'
                              : 'Ler o salmo',
                          outlined: leuHoje && esp == null,
                          onTap: () {
                            AnalyticsService.instance.logHomeTap(
                                esp?.alvo ?? (leuHoje ? 'reler' : 'ler'));
                            context.push('/salmos/${mostrado.numero}');
                          },
                        ),
                      ),
                      // A reflexão aberta é a do salmo pessoal, que o hero não mostra.
                      if (esp == null &&
                          salmo.reflexao?.isNotEmpty == true) ...[
                        const SizedBox(height: AppTheme.sp3),
                        Text(
                          'A reflexão de hoje já está aberta.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 13,
                            height: _kAlturaUi,
                            color: context.colorMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Sheet(),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Folha tonal: sentimentos, respirar e apoio
// ─────────────────────────────────────────────────────────────────────────────

class _Sheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.sp5,
        AppTheme.sp8,
        AppTheme.sp5,
        AppTheme.sp6,
      ),
      decoration: BoxDecoration(
        color: context.colorSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
        border: Border(top: BorderSide(color: context.colorBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Como você está hoje?',
            style: GoogleFonts.playfairDisplay(
              fontSize: 20,
              fontWeight: FontWeight.w400,
              height: _kAlturaUi,
              color: context.colorTitle,
            ),
          ),
          const SizedBox(height: AppTheme.sp4),
          const StaggeredEntrance(index: 5, child: _FeelingChips()),
          // Três blocos, três respiros iguais (sp12): sentimentos, respirar, e-book.
          const SizedBox(height: AppTheme.sp12),
          const StaggeredEntrance(index: 6, child: _RespirarCard()),
          const StaggeredEntrance(index: 7, child: _EbookCardSlot()),
          // Apoio: sempre o último, nunca acima do Salmo do dia.
          const _ApoioCardSlot(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Espaço do card de apoio
//
// Vazio antes do sétimo dia de uso, e vazio para sempre depois que a pessoa
// apoia ou dispensa. Enquanto a regra não resolve (leitura de disco) não reserva
// altura nenhuma: o card aparecer meio segundo depois é melhor que um buraco no
// fim da Home.
// ─────────────────────────────────────────────────────────────────────────────

class _ApoioCardSlot extends ConsumerWidget {
  const _ApoioCardSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mostrar = ref.watch(mostrarCardApoioProvider).value ?? false;
    if (!mostrar) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.sp8),
      child: ApoioCardHome(
        onDispensar: () => ref.invalidate(mostrarCardApoioProvider),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Espaço do card do e-book grátis
//
// Mesmo padrão do apoio: nada enquanto disco não respondeu, sem reservar altura.
// ─────────────────────────────────────────────────────────────────────────────

class _EbookCardSlot extends ConsumerWidget {
  const _EbookCardSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(ebooksVisiveisProvider)) return const SizedBox.shrink();
    final j = ref.watch(jornadaProvider).valueOrNull;
    final liberados = ref.watch(entitlementsProvider).valueOrNull;
    // Progresso de toda a escada: quem escolhe o alvo precisa dos dois.
    final progs = {
      for (final e in escadaEbooks)
        e.id: ref.watch(ebookProgressoProvider(e.id)).valueOrNull
    };
    if (j == null || liberados == null || progs.values.contains(null)) {
      return const SizedBox.shrink();
    }
    final hoje = ref.watch(diaCivilProvider);
    final seq = sequenciaEfetiva(j, hoje);
    final ebook = alvoDaEscada(
      liberados: liberados,
      lido: (e) => progs[e.id]!.diasLidos.length >= e.totalDias,
      aberto: (e) => progs[e.id]!.aberto,
    );
    final prog = progs[ebook.id]!;
    final estado = estadoEbook(
      sequencia: seq,
      liberado: liberados.contains(ebook.id),
      progresso: prog,
      totalDias: ebook.totalDias,
    );

    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.sp12),
      child: EbookCardHome(
        estado: estado,
        sequencia: seq,
        leuHoje: j.ultimoDia == hoje,
        ebook: ebook,
        proximoDia: proximoDia(prog.diasLidos, totalDias: ebook.totalDias),
        onVerTodos: () => context.push('/ebooks'),
        celebrar: ApoioService.instance.ebookRecemLiberado,
        onVisto: () => registrarVisaoEbook(ebook.id, estado, seq, hoje),
        onAbrir: (origem) =>
            context.push('/ebook/${ebook.id}?origem=$origem'),
      ),
    );
  }
}

// Data em português sem depender do pacote intl
String _formatDate(DateTime d) {
  const days = [
    'domingo',
    'segunda-feira',
    'terça-feira',
    'quarta-feira',
    'quinta-feira',
    'sexta-feira',
    'sábado',
  ];
  const months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];
  // weekday: 1=seg … 7=dom → índice 0=dom
  return '${days[d.weekday % 7]}, ${d.day} de ${months[d.month - 1]}';
}

// ─────────────────────────────────────────────────────────────────────────────
// Cabeçalho: wordmark + engrenagem
// ─────────────────────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'O meu ',
              children: [
                TextSpan(
                  text: 'Salmo',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: context.colorAccentText,
                  ),
                ),
              ],
            ),
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w400,
              height: _kAlturaUi,
              color: context.colorTitle,
            ),
          ),
        ),
        // Alvo de 48dp; o ícone encosta na margem (-12) como no mock.
        Transform.translate(
          offset: const Offset(AppTheme.sp3, 0),
          child: Semantics(
            label: 'Ajustes',
            button: true,
            excludeSemantics: true,
            onTap: () => context.push('/ajustes'),
            child: SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                onPressed: () => context.push('/ajustes'),
                icon: Icon(Icons.settings_outlined,
                    size: 22, color: context.colorText),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Data, "Para hoje,", "Salmo N", título e temas
// ─────────────────────────────────────────────────────────────────────────────

class _PsalmHero extends StatelessWidget {
  final Salmo salmo;

  /// Dias seguidos; só vem preenchido depois de ler hoje.
  final int seguidos;
  final DiaEspecial? dia;
  const _PsalmHero({required this.salmo, required this.seguidos, this.dia});

  @override
  Widget build(BuildContext context) {
    final esp = dia;
    final temas =
        esp != null ? '' : salmo.temas.take(2).map(temaLabel).join(' · ');
    final data = _formatDate(agoraHome());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: seguidos >= 2 ? '$data. $seguidos dias seguidos.' : data,
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              text: data,
              children: [
                if (seguidos >= 2) ...[
                  const TextSpan(text: ' · '),
                  TextSpan(
                    text: '$seguidos',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 18,
                      fontStyle: FontStyle.italic,
                      color: context.colorAccentText,
                    ),
                  ),
                  const TextSpan(text: ' dias seguidos'),
                ],
              ],
            ),
            style: GoogleFonts.instrumentSans(
              fontSize: 13,
              height: _kAlturaUi,
              // Dia especial: a data sobe um degrau de contraste (mock).
              color: esp != null ? context.colorText : context.colorMuted,
            ),
          ),
        ),
        SizedBox(height: esp != null ? AppTheme.sp6 : AppTheme.sp8),
        Text(
          esp?.sobretitulo ?? 'Para hoje,',
          style: GoogleFonts.playfairDisplay(
            fontSize: 22,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w400,
            height: _kAlturaUi,
            color: context.colorText,
          ),
        ),
        const SizedBox(height: AppTheme.sp1),
        // 60px x 2.0x passa de 320dp: encolhe só o número hero, nunca corta.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: 'Salmo ',
              children: [
                TextSpan(
                  text: '${salmo.numero}',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: context.colorAccentText,
                  ),
                ),
              ],
            ),
            style: GoogleFonts.playfairDisplay(
              fontSize: 60,
              fontWeight: FontWeight.w400,
              color: context.colorTitle,
              height: 1.05,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.sp3),
        if (salmo.titulo.isNotEmpty) ...[
          Text(
            salmo.titulo,
            style: GoogleFonts.instrumentSans(
              fontSize: 15,
              height: _kAlturaUi,
              color: context.colorText,
            ),
          ),
          const SizedBox(height: AppTheme.sp1),
        ],
        if (esp != null)
          Text(
            esp.apoio,
            style: GoogleFonts.instrumentSans(
              fontSize: 14,
              height: 1.5,
              color: context.colorText,
            ),
          ),
        if (temas.isNotEmpty)
          Text(
            temas,
            style: GoogleFonts.instrumentSans(
              fontSize: 13,
              height: _kAlturaUi,
              color: context.colorMuted,
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Versículo-âncora: fio dourado + Cormorant itálico, sem barra lateral
// ─────────────────────────────────────────────────────────────────────────────

class _AnchorVerse extends StatelessWidget {
  final String texto;
  final DiaEspecial? dia;
  const _AnchorVerse({required this.texto, this.dia});

  @override
  Widget build(BuildContext context) {
    final gold = context.colorVerse;

    final esp = dia;
    return Padding(
      padding: EdgeInsets.only(
        // Colado na linha de apoio no dia especial.
        top: esp != null ? AppTheme.sp6 : AppTheme.sp8,
        bottom: AppTheme.sp8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 28, height: 2, color: gold),
          const SizedBox(height: AppTheme.sp4),
          WordRevealText(
            text: texto,
            delay: const Duration(milliseconds: 450),
            style: GoogleFonts.cormorant(
              fontSize: 27,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w400,
              height: 1.22,
              color: gold,
            ),
          ),
          if (esp != null) ...[
            const SizedBox(height: AppTheme.sp3),
            Text(
              esp.referencia,
              style: GoogleFonts.instrumentSans(
                fontSize: 13,
                height: _kAlturaUi,
                // Sobre a luz da aurora o muted perde contraste (mock).
                color: esp.visual == VisualEspecial.aurora
                    ? context.colorText
                    : context.colorMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Respirar — pausa guiada
// ─────────────────────────────────────────────────────────────────────────────

class _RespirarCard extends StatelessWidget {
  const _RespirarCard();

  @override
  Widget build(BuildContext context) {
    void abrir() {
      HapticFeedback.selectionClick();
      AnalyticsService.instance.logHomeTap('respirar');
      context.push('/respirar');
    }

    return Semantics(
      label: 'Respirar um minuto, com o Salmo 46',
      button: true,
      excludeSemantics: true,
      onTap: abrir,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: abrir,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 168),
          // Orbe no topo, texto colado embaixo com 8dp, como o mock.
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _Orbe(),
              Padding(
                padding: const EdgeInsets.only(bottom: AppTheme.sp2),
                child: Column(
                  children: [
                    Text(
                      'Respirar um minuto',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 16,
                          height: _kAlturaUi,
                          color: context.colorTitle),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'com o Salmo 46',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13,
                          height: _kAlturaUi,
                          color: context.colorMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Orbe que respira: ciclo de 6s (3s + reverse). Parada com "remover animações".
class _Orbe extends StatefulWidget {
  const _Orbe();

  @override
  State<_Orbe> createState() => _OrbeState();
}

class _OrbeState extends State<_Orbe> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
    value: 0.5,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final o1 = dark
        ? AppColors.cobalt350.withValues(alpha: .95)
        : AppColors.cobalt500.withValues(alpha: .45);
    final o2 = AppColors.cobalt500.withValues(alpha: dark ? .75 : .22);
    final t = CurvedAnimation(parent: _c, curve: Curves.easeInOut);

    return ExcludeSemantics(
      child: SizedBox(
        width: 112,
        height: 112,
        child: AnimatedBuilder(
          animation: t,
          builder: (_, child) => Opacity(
            opacity: .7 + .3 * t.value,
            child: Transform.scale(scale: .88 + .24 * t.value, child: child),
          ),
          // ponytail: se o blur pesar em aparelho fraco, trocar por gradiente
          // mais suave sem ImageFiltered.
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.24, -0.36),
                    radius: 0.92,
                    colors: [o1, o2, o2.withValues(alpha: 0)],
                    stops: const [0, .55, .75],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sentimentos: cada chip abre a coleção correspondente (/colecoes/:id)
// ─────────────────────────────────────────────────────────────────────────────

/// Altura de linha dos textos de UI do mock (line-height normal).
const _kAlturaUi = 1.25;

const _kSentimentos = [
  ('ansiedade', 'Ansiedade'),
  ('sono', 'Sono'),
  ('gratidao', 'Gratidão'),
  ('luto', 'Luto'),
  ('esperanca', 'Esperança'),
  ('perdao', 'Perdão'),
  ('louvor', 'Louvor'),
  ('protecao', 'Proteção'),
];

class _FeelingChips extends ConsumerWidget {
  const _FeelingChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Emoção salva (onboarding/Ajustes) abre a faixa e é a líder; sem ela
    // (ou 'paz', sem chip), ordem padrão e nenhum líder.
    final salva = ref.watch(emocaoInicialProvider).colecaoId;
    final lider = _kSentimentos.where((c) => c.$1 == salva);
    return Wrap(
      spacing: AppTheme.sp2,
      runSpacing: AppTheme.sp2,
      children: [
        for (final (id, label) in [
          ...lider,
          ..._kSentimentos.where((c) => c.$1 != salva),
        ])
          _FeelingChip(
              id: id, label: label, lead: lider.isNotEmpty && id == salva),
      ],
    );
  }
}

class _FeelingChip extends StatelessWidget {
  final String id;
  final String label;
  final bool lead;
  const _FeelingChip(
      {required this.id, required this.label, this.lead = false});

  @override
  Widget build(BuildContext context) {
    void abrir() {
      HapticFeedback.selectionClick();
      AnalyticsService.instance.logHomeTap('colecao', collectionId: id);
      context.push('/colecoes/$id');
    }

    return Semantics(
      label: '$label${lead ? ', sua escolha' : ''}. '
          'Abrir os Salmos para ${label.toLowerCase()}.',
      button: true,
      excludeSemantics: true,
      onTap: abrir,
      child: Material(
        color: context.colorBg,
        shape: StadiumBorder(
          side: lead
              ? BorderSide(color: context.colorAccentText, width: 1.5)
              : BorderSide(color: context.colorBorder),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: abrir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 14,
                        color: lead ? context.colorTitle : context.colorText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Botões CTA
// ─────────────────────────────────────────────────────────────────────────────

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  /// Contorno em vez de preenchido: o Salmo de hoje já foi lido.
  final bool outlined;

  const _PrimaryButton({
    required this.label,
    this.onTap,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    // Preenchimento sólido com creme por cima: cobalt500 nos dois modos
    // (6.08:1). Com o acento do tema escuro cairia para 4.10:1.
    final accent = context.colorAccentFill;
    final cor = outlined ? context.colorAccent : accent;

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: outlined ? Colors.transparent : accent,
          shape: StadiumBorder(
            side:
                outlined ? BorderSide(color: cor, width: 1.5) : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppTheme.sp4),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: outlined
                          ? context.colorAccentText
                          : AppColors.nightCream,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Estados de erro / vazio
// ─────────────────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorView({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => ErrorStateView(
        titulo: 'Não consegui carregar o Salmo de hoje',
        mensagem: 'Verifique sua conexão e tente de novo.',
        acaoLabel: 'Tentar de novo',
        onAcao: onRetry,
      );
}

class _EmptyView extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyView({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => ErrorStateView(
        titulo: 'Nenhum Salmo por aqui ainda',
        mensagem: 'Tente de novo em instantes.',
        icon: Icons.menu_book_outlined,
        acaoLabel: 'Tentar de novo',
        onAcao: onRetry,
      );
}
