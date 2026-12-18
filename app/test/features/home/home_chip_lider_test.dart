import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/features/home/home_screen.dart';

import '../../a11y/text_scale_harness.dart';
import 'home_fixtures.dart';

/// O chip líder da faixa de sentimentos segue a emoção salva.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  Future<void> home(WidgetTester t, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    await renderizar(t, const HomeScreen(),
        nome: 'home chip lider',
        escala: 1.0,
        overrides: [...overridesPadrao(), salmoFixo()]);
    await t.pumpAndSettle();
  }

  testWidgets('emoção salva: chip vai primeiro e é o líder', (t) async {
    final h = t.ensureSemantics();
    await home(t, {AppConstants.prefEmocaoInicial: 'sono'});

    expect(
        find.bySemanticsLabel('Sono, sua escolha. Abrir os Salmos para sono.'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Ansiedade. Abrir os Salmos para ansiedade.'),
        findsOneWidget);
    expect(t.getTopLeft(find.text('Sono')).dy,
        lessThanOrEqualTo(t.getTopLeft(find.text('Ansiedade')).dy));
    expect(t.getTopLeft(find.text('Sono')).dx,
        lessThan(t.getTopLeft(find.text('Ansiedade')).dx));
    h.dispose();
  });

  testWidgets('sem emoção salva: nenhum líder', (t) async {
    final h = t.ensureSemantics();
    await home(t, {});

    expect(find.bySemanticsLabel(RegExp('sua escolha')), findsNothing);
    expect(find.bySemanticsLabel('Ansiedade. Abrir os Salmos para ansiedade.'),
        findsOneWidget);
    h.dispose();
  });
}
