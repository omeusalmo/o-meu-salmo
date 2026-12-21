import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/data/dia_especial.dart';
import 'package:salmos_app/data/providers/salmos_providers.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:salmos_app/features/home/home_screen.dart';

import '../../a11y/text_scale_harness.dart';
import 'home_fixtures.dart';

class _DiaFalso extends DiaCivilNotifier {
  static int dia = 0;
  @override
  int build() => dia;
  @override
  int sincronizar() => dia;
}

/// Home no dia especial: o hero troca, o salmo pessoal segue por baixo.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> home(WidgetTester t, DateTime d) {
    _DiaFalso.dia = diaCivil(d);
    return renderizar(
      t,
      const HomeScreen(),
      nome: 'home especial',
      escala: 1.0,
      overrides: [
        ...overridesPadrao(),
        salmoFixo(), // pessoal: Salmo 23
        jornadaFalsa((ultimoDia: 0, dias: 0)),
        diaCivilProvider.overrideWith(_DiaFalso.new),
        // overridesPadrao desliga o dia especial; aqui ele vale de verdade.
        diaEspecialProvider.overrideWith((ref) => diaEspecialDe(
            DateTime.fromMillisecondsSinceEpoch(
                ref.watch(diaCivilProvider) * 86400000,
                isUtc: true))),
      ],
    );
  }

  testWidgets('24/12: hero de Natal com Salmo 96', (t) async {
    await home(t, DateTime(2026, 12, 24));
    expect(find.text('Noite de Natal,'), findsOneWidget);
    expect(find.text('Para hoje,'), findsNothing);
    expect(find.text('Ler o salmo'), findsOneWidget);
    expect(find.textContaining('Alegrem-se os céus', findRichText: true),
        findsOneWidget);
    expect(find.text('Salmo 96:11'), findsOneWidget);
    expect(find.text('A reflexão de hoje já está aberta.'), findsNothing);
  });

  testWidgets('31/12: aurora com Salmo 126', (t) async {
    await home(t, DateTime(2026, 12, 31));
    expect(find.text('Último dia do ano,'), findsOneWidget);
    expect(find.text('Salmo 126:5'), findsOneWidget);
  });

  testWidgets('dia normal: Home de sempre', (t) async {
    await home(t, DateTime(2026, 12, 23));
    expect(find.text('Para hoje,'), findsOneWidget);
    expect(find.text('Noite de Natal,'), findsNothing);
    expect(find.text('Salmo 96:11'), findsNothing);
  });
}
