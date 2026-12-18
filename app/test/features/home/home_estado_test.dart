import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/data/jornada.dart';
import 'package:salmos_app/data/providers/jornada_provider.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:salmos_app/features/home/home_screen.dart';

import '../../a11y/text_scale_harness.dart';

class _FakeJornada extends JornadaNotifier {
  final Jornada j;
  _FakeJornada(this.j);

  @override
  Future<Jornada> build() async => j;
}

/// Botão Ler/Reler e a contagem como recompensa na linha da data.
void main() {
  final hoje = diaCivil(DateTime.now());

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> home(WidgetTester t, Jornada j) => renderizar(
        t,
        const HomeScreen(),
        nome: 'home estado',
        escala: 1.0,
        overrides: [
          ...overridesPadrao(),
          jornadaProvider.overrideWith(() => _FakeJornada(j)),
        ],
      );

  final seguidos = find.textContaining('5 dias seguidos', findRichText: true);

  testWidgets('não leu hoje: botão cheio e sem contagem', (t) async {
    await home(t, (ultimoDia: hoje - 1, dias: 5));

    expect(find.text('Ler o salmo'), findsOneWidget);
    expect(find.text('Reler o salmo'), findsNothing);
    expect(seguidos, findsNothing);
  });

  testWidgets('leu hoje com 5 dias: "Reler" e sufixo na data', (t) async {
    final h = t.ensureSemantics();
    await home(t, (ultimoDia: hoje, dias: 5));

    expect(find.text('Reler o salmo'), findsOneWidget);
    expect(find.text('Ler o salmo'), findsNothing);
    expect(seguidos, findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'\. 5 dias seguidos\.$')),
        findsOneWidget);
    h.dispose();
  });

  testWidgets('leu hoje com 1 dia: sem contagem', (t) async {
    await home(t, (ultimoDia: hoje, dias: 1));

    expect(find.text('Reler o salmo'), findsOneWidget);
    expect(find.textContaining('dias seguidos', findRichText: true),
        findsNothing);
  });
}
