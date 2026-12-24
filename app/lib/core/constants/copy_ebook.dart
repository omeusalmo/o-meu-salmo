/// Copy do e-book grátis (card da Home, sheet e leitor), num arquivo só, como
/// `copy_apoio.dart`. Passou pelo no-ai-slop em 2026-12-21. Sem emoji, sem
/// travessão, sem "comprar": nada aqui pode soar como isca de compra.
class CopyEbook {
  CopyEbook._();

  static const eyebrow = 'E-book';
  static const titulo = '7 dias de paz com os Salmos';

  // Bloqueado / progresso
  static const bloqueadoCorpo =
      'Sete leituras curtas. Libera quando você lê o salmo do dia sete dias '
      'seguidos.';
  static String contador(int x) => '$x de 7';
  static String faltam(int n) => n == 1 ? 'Falta 1 dia.' : 'Faltam $n dias.';
  static const faltaHoje = 'Leia o salmo de hoje para a contagem seguir.';

  // Novo
  static const novoSelo = 'Novo';
  static const celebracao = 'Sete dias seguidos.';
  static const novoCorpo = 'Liberado. Sete dias, de cinco a dez minutos cada.';
  static const novoCta = 'Ler agora';

  // Liberado / lido
  static String continuar(int dia) => 'Continuar no dia $dia';
  static const lidoCorpo = 'Para reler quando precisar.';
  static const lidoCta = 'Reler';

  // Sheet
  static const sheetTitulo = 'Como funciona';
  static const sheetCorpo =
      'Este e-book é um agradecimento por voltar todo dia. Ele é liberado quando '
      'você lê o salmo do dia sete dias seguidos. Se pular um dia, a contagem '
      'recomeça, e tudo bem. Depois de liberado, fica com você para sempre.';
  static const sheetFechar = 'Entendi';

  // Leitor
  static const sumario = 'Sumário';
  static const anterior = 'Anterior';
  static const proximo = 'Próximo';
  static const naoLiberado = 'Este e-book ainda não foi liberado.';
  static const voltar = 'Voltar';
}
