import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/main.dart';
import 'package:salmos_app/shared/horario.dart';

import 'text_scale_harness.dart';

class _Notificacao extends NotificationService {
  @override
  Future<bool> avisosLiberados() async => true;

  @override
  Future<void> cancelarJanela() async {}
}

/// Sem os delegates, o seletor de horário e os rótulos que o TalkBack lê saíam
/// em inglês, mesmo num app só em português.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  testWidgets('seletor e rótulos do sistema em português, até em aparelho em inglês',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    NotificationService.instance = _Notificacao();
    addTearDown(() => NotificationService.instance = NotificationService());
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('omeusalmo/widget'), (_) async => null);
    t.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);

    await t.pumpWidget(
      ProviderScope(overrides: overridesPadrao(), child: const SalmosApp()),
    );
    await t.pump();
    final context = t.element(find.byType(Scaffold).first);

    expect(Localizations.localeOf(context), const Locale('pt', 'BR'));
    expect(MaterialLocalizations.of(context).backButtonTooltip, 'Voltar');

    escolherHorario(context, 21, 0);
    await t.pump(const Duration(milliseconds: 500));

    expect(find.text('Horário do Salmo do dia'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('PM'), findsNothing, reason: 'pt-BR usa 24 horas');
    expect(find.bySemanticsLabel(RegExp('Select|Switch to|Dismiss')),
        findsNothing);

    Navigator.of(t.element(find.byType(TimePickerDialog))).pop();
    await t.pump(const Duration(milliseconds: 500));

    // Digitando, 23:02 tem de valer mesmo em aparelho ajustado para 12 horas:
    // o mostrador pt-BR é de 24, e o campo de texto recusava horas acima de 12.
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(500, 1000);
    addTearDown(t.view.reset);
    TimeOfDay? escolhido;
    escolherHorario(context, 7, 0).then((h) => escolhido = h);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byIcon(Icons.keyboard_outlined));
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(TextField).first, '23');
    await t.enterText(find.byType(TextField).last, '02');
    await t.tap(find.text('OK'));
    await t.pump(const Duration(milliseconds: 500));
    expect(escolhido, const TimeOfDay(hour: 23, minute: 2));

    // Esvazia o temporizador da splash.
    await t.pump(const Duration(seconds: 3));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 3));
  });
}
