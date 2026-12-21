/// Dias especiais do calendário (Natal e Ano Novo), regra pura e anual.
///
/// Não mexe no Salmo do dia pessoal: só decide o que a Home destaca hoje.
library;

enum VisualEspecial { estrela, aurora }

class DiaEspecial {
  final String sobretitulo;
  final int salmo;

  /// Índice (base 0) do versículo âncora em `Salmo.versiculos`.
  final int versiculo;
  final String apoio;

  /// Valor de `logHomeTap`.
  final String alvo;
  final VisualEspecial visual;

  const DiaEspecial({
    required this.sobretitulo,
    required this.salmo,
    required this.versiculo,
    required this.apoio,
    required this.alvo,
    required this.visual,
  });

  /// "Salmo 96:11".
  String get referencia => 'Salmo $salmo:${versiculo + 1}';

  // `sobretitulo` é único por variante: evita recomputar a Home à toa.
  @override
  bool operator ==(Object other) =>
      other is DiaEspecial && other.sobretitulo == sobretitulo;
  @override
  int get hashCode => sobretitulo.hashCode;
}

const _natal = (
  salmo: 96,
  versiculo: 10,
  apoio: 'Para quem celebra e para quem sente falta de alguém hoje.',
);

/// Só mês e dia contam (data civil local do aparelho).
DiaEspecial? diaEspecialDe(DateTime d) {
  if (d.month == 12 && (d.day == 24 || d.day == 25)) {
    return DiaEspecial(
      sobretitulo: d.day == 24 ? 'Noite de Natal,' : 'Dia de Natal,',
      salmo: _natal.salmo,
      versiculo: _natal.versiculo,
      apoio: _natal.apoio,
      alvo: 'natal',
      visual: VisualEspecial.estrela,
    );
  }
  if (d.month == 12 && d.day == 31) {
    return const DiaEspecial(
      sobretitulo: 'Último dia do ano,',
      salmo: 126,
      versiculo: 4,
      apoio:
          'Um salmo para entrar no ano novo com esperança, mesmo que este tenha sido difícil.',
      alvo: 'ano_novo',
      visual: VisualEspecial.aurora,
    );
  }
  return null;
}
