import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/extensions/build_context_extensions.dart';
import '../../data/dia_especial.dart';

/// Quanto a luz da aurora desce por baixo da folha tonal (o hero vira "chão").
const double kAuroraSobra = 22;

/// Ilustração atrás do hero de um dia especial. Só luz e traço fino: nunca
/// texto, nunca interativa. Traduzida dos mocks `especial-natal-explora.html`
/// (D1 Estrela de Belém) e `especial-ano-novo-aurora.html` (V1 Aurora ampla).
class DiaEspecialArte extends StatelessWidget {
  final VisualEspecial visual;
  const DiaEspecialArte({super.key, required this.visual});

  @override
  Widget build(BuildContext context) {
    final escuro = context.isDark;
    final gold = context.colorVerse;
    // Fonte grande empurra o texto por cima da luz: o mock apaga para 30%.
    final opacidade =
        MediaQuery.textScalerOf(context).scale(10) >= 15 ? .3 : 1.0;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: ClipRect(
          child: Opacity(
            opacity: opacidade,
            child: CustomPaint(
              size: Size.infinite,
              painter: visual == VisualEspecial.estrela
                  ? _Estrela(escuro: escuro, gold: gold)
                  : _Aurora(escuro: escuro, gold: gold),
            ),
          ),
        ),
      ),
    );
  }
}

/// Elipse com gradiente radial: [cores] de 0 a 1 do centro à borda.
void _elipse(Canvas c, Offset centro, double rx, double ry, List<Color> cores,
    List<double> stops) {
  c.save();
  c.translate(centro.dx, centro.dy);
  c.scale(1, ry / rx);
  c.drawCircle(
    Offset.zero,
    rx,
    Paint()
      ..shader = RadialGradient(colors: cores, stops: stops)
          .createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
  );
  c.restore();
}

class _Estrela extends CustomPainter {
  final bool escuro;
  final Color gold;
  _Estrela({required this.escuro, required this.gold});

  // Comprimento dos 16 raios, de 22,5 em 22,5 graus a partir de leste.
  static const _raios = [
    420, 90, 190, 90, 150, 90, 100, 90, 420, 90, 190, 90, 420, 90, 190, 90 //
  ];

  @override
  void paint(Canvas c, Size s) {
    final warm = escuro ? const Color(0xFFD6B264) : const Color(0xFFB8892F);
    // Sangra no canto superior direito, abaixo do cabeçalho.
    final o = Offset(s.width - 52, 104);

    // Halo dourado atrás do texto, bem suave.
    _elipse(
        c,
        Offset(s.width * .28, s.height * .42),
        s.width * .62,
        s.height * .30,
        [gold.withValues(alpha: escuro ? .09 : .06), gold.withValues(alpha: 0)],
        [0, .72]);

    _elipse(c, o, 120, 120, [
      warm.withValues(alpha: escuro ? .38 : .26),
      warm.withValues(alpha: 0),
    ], [
      0,
      1
    ]);

    // Raios finos, apagados por uma máscara radial (some antes do texto).
    final area = Offset.zero & s;
    c.saveLayer(area, Paint());
    final traco = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      traco
        ..color = gold.withValues(alpha: escuro ? .7 : .55)
        ..strokeWidth = i % 4 == 0 ? 1.2 : .9;
      c.drawLine(o, o + Offset(math.cos(a), math.sin(a)) * _raios[i].toDouble(),
          traco);
    }
    c.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const RadialGradient(
          colors: [
            Color(0xFFFFFFFF),
            Color(0x8CFFFFFF),
            Color(0x0DFFFFFF),
          ],
          stops: [0, .35, 1],
        ).createShader(Rect.fromCircle(center: o, radius: 330)),
    );
    c.restore();

    // Estrela de quatro pontas.
    final p = Path()
      ..moveTo(o.dx, o.dy - 30)
      ..quadraticBezierTo(o.dx + 3, o.dy - 3, o.dx + 30, o.dy)
      ..quadraticBezierTo(o.dx + 3, o.dy + 3, o.dx, o.dy + 30)
      ..quadraticBezierTo(o.dx - 3, o.dy + 3, o.dx - 30, o.dy)
      ..quadraticBezierTo(o.dx - 3, o.dy - 3, o.dx, o.dy - 30)
      ..close();
    c.drawPath(p, Paint()..color = gold.withValues(alpha: .95));
    c.drawCircle(
        o,
        2.4,
        Paint()
          ..color = escuro ? const Color(0xFFEEF0FC) : const Color(0xFFF5F7FE));
  }

  @override
  bool shouldRepaint(_Estrela o) => o.escuro != escuro || o.gold != gold;
}

/// A caixa de pintura já inclui [kAuroraSobra] por baixo do hero.
class _Aurora extends CustomPainter {
  final bool escuro;
  final Color gold;
  _Aurora({required this.escuro, required this.gold});

  @override
  void paint(Canvas c, Size s) {
    final sun = escuro ? const Color(0xFFF6CF8A) : const Color(0xFFFFD79A);
    final halo = escuro
        ? const Color(0x8CF6BE6E) // .55
        : const Color(0x99FFB860); // .60
    final h0 = escuro ? const Color(0x85EEA054) : const Color(0x8CFFB05C);
    final h1 = escuro ? const Color(0x4DD67670) : const Color(0x6BFFA894);
    final h2 = escuro ? const Color(0x612A47DD) : const Color(0x4DFFD6B0);

    // Do pé para cima: âmbar, pêssego, cobalto noturno, nada.
    c.drawRect(
      Rect.fromLTWH(0, s.height - 520, s.width, 520),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [h0, h1, h2, h2.withValues(alpha: 0)],
          stops: const [0, .16, .42, .8],
        ).createShader(Rect.fromLTWH(0, s.height - 520, s.width, 520)),
    );

    _elipse(c, Offset(s.width / 2, s.height), s.width * .7, 300,
        [halo, halo.withValues(alpha: 0)], [0, .72]);

    // Sol de 116dp, metade atrás da folha tonal.
    final centro = Offset(s.width / 2, s.height - 22);
    c.drawCircle(
        centro,
        68,
        Paint()
          ..color = halo
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20));
    c.drawCircle(
      centro,
      58,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFF3D0), sun, halo],
          stops: const [0, .55, 1],
        ).createShader(
            Rect.fromCircle(center: centro, radius: 58 * math.sqrt2)),
    );

    // Linha do horizonte, no topo da folha.
    final y = s.height - kAuroraSobra - 1;
    final r = Rect.fromLTWH(s.width * .04, y, s.width * .92, 1);
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(colors: [
          gold.withValues(alpha: 0),
          gold.withValues(alpha: .8),
          gold.withValues(alpha: .8),
          gold.withValues(alpha: 0),
        ], stops: const [
          0,
          .18,
          .82,
          1
        ]).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_Aurora o) => o.escuro != escuro || o.gold != gold;
}
