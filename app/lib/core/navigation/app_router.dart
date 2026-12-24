import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics_service.dart';
import '../apoio/apoio_service.dart';
import '../constants/app_constants.dart';

import '../extensions/build_context_extensions.dart';
import '../../shared/widgets/error_state_view.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/colecoes/colecoes_screen.dart';
import '../../features/colecoes/detalhe_colecao_screen.dart';
import '../../features/salmos/todos_salmos_screen.dart';
import '../../features/salmos/leitura_salmo_screen.dart';
import '../../features/favoritos/favoritos_screen.dart';
import '../../features/compositor/compositor_screen.dart';
import '../../features/ajustes/ajustes_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../ebooks_gate.dart';
import '../../features/ebook/ebook_reader_screen.dart';
import '../../features/ebook/ebooks_screen.dart';
import '../../features/respirar/respirar_screen.dart';
import '../../shared/widgets/main_shell.dart';

// ── Portão de entrada ────────────────────────────────────────────────────────
// Um link externo substitui o initialLocation: sem este portão ele pulava a
// splash (início de sessão, reagendamento) e o onboarding.

/// A splash já decidiu o destino desta execução.
bool _entrou = false;
String? _linkPendente;

/// Chamado pela splash ao decidir o destino: dali em diante os links passam.
/// Devolve, uma vez só, o destino pedido por link antes disso.
String? liberarEntrada() {
  _entrou = true;
  final link = _linkPendente;
  _linkPendente = null;
  return link;
}

@visibleForTesting
void reiniciarPortao() {
  _entrou = false;
  _linkPendente = null;
}

FutureOr<String?> _portao(BuildContext context, GoRouterState state) {
  // O link chega inteiro (esquema e host); só caminho e query interessam.
  final uri = state.uri;
  if (uri.path == '/splash') return null;
  if (!_entrou) {
    // 'omeusalmo:///' não aponta para tela nenhuma: segue o caminho normal.
    if (uri.path.length > 1) {
      _linkPendente = Uri(
        path: uri.path,
        query: uri.hasQuery ? uri.query : null,
      ).toString();
    }
    return '/splash';
  }
  if (uri.path == '/onboarding') return null;
  // App vivo no meio do onboarding: link não pula as telas que faltam.
  return SharedPreferences.getInstance().then((prefs) =>
      (prefs.getBool(AppConstants.prefOnboardingDone) ?? false)
          ? null
          : '/onboarding');
}

/// Antes da data do toggle, links para e-book caem na Home.
String? _soComEbooks(BuildContext context, GoRouterState state) =>
    ebooksVisiveisAgora() ? null : '/';

final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  redirect: _portao,
  debugLogDiagnostics: false,
  // screen_view automático nas 11 telas. Respeita o opt-out: se a coleta
  // estiver desligada o SDK descarta o evento, não há gate a fazer aqui.
  observers: AnalyticsService.instance.observers,
  // Rota desconhecida (ex.: deep link inválido) cai numa tela com saída,
  // nunca na tela de erro crua do go_router.
  errorBuilder: (context, state) => Scaffold(
    backgroundColor: context.colorBg,
    body: SafeArea(
      child: ErrorStateView(
        titulo: 'Página não encontrada',
        mensagem: 'O link que você abriu não existe ou saiu do ar.',
        icon: Icons.explore_off_outlined,
        acaoLabel: 'Voltar ao início',
        onAcao: () => context.go('/home'),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (_, __) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      name: 'onboarding',
      builder: (_, __) => const OnboardingScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/home',
            name: 'home',
            builder: (_, __) => const HomeScreen(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/colecoes',
            name: 'colecoes',
            builder: (_, __) => const ColecoesScreen(),
            routes: [
              GoRoute(
                path: ':id',
                name: 'colecao_detalhe',
                pageBuilder: (_, state) => _fadeSlide(
                  state,
                  DetalheColecaoScreen(
                    colecaoId: state.pathParameters['id']!,
                  ),
                ),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/salmos',
            name: 'salmos',
            builder: (_, __) => const TodosSalmosScreen(),
            routes: [
              GoRoute(
                path: ':numero',
                name: 'leitura_salmo',
                pageBuilder: (_, state) => _fadeSlide(
                  state,
                  LeituraSalmoScreen(
                    numero: int.tryParse(state.pathParameters['numero']!) ?? 1,
                  ),
                ),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/favoritos',
            name: 'favoritos',
            builder: (_, __) => const FavoritosScreen(),
          ),
        ]),
      ],
    ),

    // Rotas modais — deslizam de baixo para cima
    GoRoute(
      path: '/compositor',
      name: 'compositor',
      pageBuilder: (_, state) {
        final n = int.tryParse(state.uri.queryParameters['numero'] ?? '') ?? 0;
        return _slideUp(state, CompositorScreen(numero: n));
      },
    ),
    GoRoute(
      path: '/ajustes',
      name: 'ajustes',
      pageBuilder: (_, state) => _slideUp(state, const AjustesScreen()),
    ),
    GoRoute(
      path: '/ebooks',
      name: 'ebooks',
      redirect: _soComEbooks,
      pageBuilder: (_, state) => _slideUp(state, const EbooksScreen()),
    ),
    GoRoute(
      path: '/ebook/:id',
      name: 'ebook',
      redirect: _soComEbooks,
      pageBuilder: (_, state) => _slideUp(
        state,
        EbookReaderScreen(
          id: state.pathParameters['id']!,
          origem: state.uri.queryParameters['origem'] ?? 'link',
        ),
      ),
    ),
    GoRoute(
      path: '/respirar',
      name: 'respirar',
      pageBuilder: (_, state) {
        // Quem procura um minuto de pausa não recebe pedido de avaliação nem de
        // apoio na saída. Marcado aqui, e não na tela, para a RespirarScreen
        // continuar sem estado. Idempotente: reconstruir a página não muda nada.
        ApoioService.instance.marcarRespirar();
        return _slideUp(state, const RespirarScreen());
      },
    ),
  ],
);

// Transição suave para push dentro de aba: fade + leve subida
CustomTransitionPage<void> _fadeSlide(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      // Sem name o FirebaseAnalyticsObserver ignora a tela: era por isso que
      // leitura de salmo e detalhe de coleção nunca apareciam no screen_view.
      name: state.name ?? state.path,
      child: child,
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 0.035),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    );

// Transição modal: desliza de baixo para cima
CustomTransitionPage<void> _slideUp(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      // Sem name o FirebaseAnalyticsObserver ignora a tela: era por isso que
      // leitura de salmo e detalhe de coleção nunca apareciam no screen_view.
      name: state.name ?? state.path,
      child: child,
      transitionDuration: const Duration(milliseconds: 400),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.0, 1.0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    );
