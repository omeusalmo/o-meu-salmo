/// Copy dos e-books (card da Home, biblioteca, sheet e leitor), num arquivo só, como
/// `copy_apoio.dart`. Passou pelo no-ai-slop em 2026-12-21. Sem emoji, sem
/// travessão, sem "comprar": nada aqui pode soar como isca de compra.
class CopyEbook {
  CopyEbook._();

  static const eyebrow = 'E-book';

  // Bloqueado / progresso. [meta] = dias seguidos que liberam (7 ou 14).
  static String bloqueadoCorpo(int meta) =>
      'Libera quando você lê o salmo do dia $meta dias seguidos.';
  static String contador(int x, int meta) => '$x de $meta';
  static String faltam(int n) => n == 1 ? 'Falta 1 dia.' : 'Faltam $n dias.';
  static const faltaHoje = 'Leia o salmo de hoje para a contagem seguir.';

  // Novo
  static const novoSelo = 'Novo';
  static String celebracao(int meta) => '$meta dias seguidos.';
  static const novoCorpo = 'Liberado. Fica com você para sempre.';
  static const novoCta = 'Ler agora';

  // Liberado / lido
  static String continuar(int dia) => 'Continuar no dia $dia';
  static const lidoCorpo = 'Para reler quando precisar.';
  static const lidoCta = 'Reler';
  static const verTodos = 'Ver todos os e-books';

  // Sheet
  static const sheetTitulo = 'Como funciona';
  static String sheetCorpo(int meta) =>
      'Este e-book é um agradecimento por voltar todo dia. Ele é liberado '
      'quando você lê o salmo do dia $meta dias seguidos. Se pular um dia, a '
      'contagem recomeça, e tudo bem. Depois de liberado, fica com você para '
      'sempre.';
  static const sheetFechar = 'Entendi';

  // Biblioteca
  static const biblioteca = 'E-books';
  static const bibliotecaIntro =
      'Leituras curtas, um dia de cada vez. Ficam no seu aparelho.';
  static const secaoSua = 'Na sua biblioteca';
  static const secaoSuaVazia =
      'Os e-books que você liberar ou comprar aparecem aqui.';
  static const secaoLiberar = 'Libere com a leitura diária';
  static const secaoLoja = 'À venda';
  static const abertoParaTodos = 'Aberto para todos.';
  static String liberaEm(int n) => 'Libera com $n dias seguidos.';
  static String progresso(int lidos, int total) => '$lidos de $total dias lidos';
  static const ler = 'Ler';
  static const reler = 'Reler';
  static String continuarNoDia(int dia) => 'Continuar no dia $dia';
  static String precoCta(String preco) => 'Liberar por $preco';
  static const comprado = 'É seu. Fica neste app para sempre.';
  static const apoioLibera =
      'Quem apoia com R\$ 9,99 ou mais recebe Noites e Proteção neste '
      'aparelho.';
  static const lutoColecao =
      'Ler o e-book: 14 dias para quem perdeu alguém querido';
  static const compraErro =
      'Não deu para concluir agora. Se houve cobrança, o e-book chega sozinho '
      'em alguns instantes.';
  static const compraOk = 'Pronto. O e-book é seu.';

  // Restaurar
  static const restaurar = 'Restaurar compras';
  static const restaurarSub = 'Traz de volta os e-books comprados nesta conta da Play. Os que vieram '
      'pelo apoio ficam só neste aparelho.';
  static const restaurado = 'Pronto. O que foi comprado nesta conta da Play já está liberado.';
  static const restauradoFalha =
      'Não foi possível consultar a Play Store agora.';

  static const indisponivel = 'Este e-book não está disponível nesta versão.';

  // Leitor
  static const sumario = 'Sumário';
  static const anterior = 'Anterior';
  static const proximo = 'Próximo';
  static const naoLiberado = 'Este e-book ainda não foi liberado.';
  static const voltar = 'Voltar';
}
