import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/features/onboarding/onboarding_screen.dart';

import '../../a11y/text_scale_harness.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await carregarFontesReais();
    await SalmosFixture.aquecer();
  });

  testWidgets('escolha de humor em 2.0x: sem overflow nem reticências',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 800);
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: overridesPadrao(),
      child: MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('pt', 'BR')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: const OnboardingScreen(),
      ),
    ));
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(2);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    final label = find.text('Esperançoso(a)');
    expect(label, findsOneWidget);
    final rp = t.renderObject<RenderParagraph>(label);
    expect(rp.didExceedMaxLines, isFalse);
    expect(t.widget<Text>(label).overflow, isNull);
    expect(t.takeException(), isNull); // overflow de layout
    // Continuar alcançável por rolagem (a tela rola).
    await t.dragUntilVisible(
      find.text('Continuar').hitTestable(),
      find.byType(SingleChildScrollView).hitTestable().first,
      const Offset(0, -100),
    );
  });
}
