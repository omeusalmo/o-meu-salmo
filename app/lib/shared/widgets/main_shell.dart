import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/extensions/build_context_extensions.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/salmos_providers.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Todo caminho de entrada passa por aqui: mantém a liberação da reflexão do
    // Salmo do dia gravada (ver unlockedPsalmsProvider).
    ref.listen(unlockedPsalmsProvider, (_, __) {});
    // A splash deixa a barra de status clara; aqui ela passa a seguir o tema, e
    // a barra de navegação do sistema ganha a cor da tab bar.
    final icones = context.isDark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icones,
        statusBarBrightness: context.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: context.colorSurface,
        systemNavigationBarIconBrightness: icones,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: context.colorBg,
        body: navigationShell,
        bottomNavigationBar: MainTabBar(
          selectedIndex: navigationShell.currentIndex,
          onSelected: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
        ),
      ),
    );
  }
}

/// Tab bar do mock: surface, fio de 0.5 no topo, ícones outline 24, label 13.
///
/// Escala: o label ocupa 1/4 da largura (80dp em 320dp) e "Coleções" é palavra
/// única: a 2.0x pede 113dp e seria cortada (medido em text_scale_test). O maior
/// teto que cabe em 320dp é ~1.41x (Favoritos/Coleções a 2.0x pedem 113dp para 80dp); usamos 1.35x, o mesmo do mock. Ícone e alvo
/// (56dp) não escalam.
class MainTabBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const MainTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const maxLabelScale = 1.35;

  static const _tabs = <(IconData, String)>[
    (Icons.home_outlined, 'Início'),
    (Icons.grid_view_outlined, 'Coleções'),
    (Icons.menu_book_outlined, 'Salmos'),
    (Icons.favorite_border, 'Favoritos'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colorSurface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.colorBorder, width: 0.5)),
        ),
        padding: const EdgeInsets.symmetric(vertical: AppTheme.sp2),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(child: _Tab(
                  icon: _tabs[i].$1,
                  label: _tabs[i].$2,
                  posicao: 'guia ${i + 1} de ${_tabs.length}',
                  selected: i == selectedIndex,
                  onTap: () => onSelected(i),
                )),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final IconData icon;
  final String label;
  final String posicao;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.icon,
    required this.label,
    required this.posicao,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.colorAccentText : context.colorMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $posicao',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 2),
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: MainTabBar.maxLabelScale,
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 13,
                    color: color,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
