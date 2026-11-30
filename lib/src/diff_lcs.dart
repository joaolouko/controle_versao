/// Diff entre duas versões de um arquivo usando LCS (Longest Common
/// Subsequence, ou Subsequência Comum Mais Longa) de LINHAS.
///
/// A LCS é resolvida por Programação Dinâmica bottom-up: preenchemos uma
/// tabela (n+1) x (m+1) em que cada célula guarda o tamanho da LCS entre
/// os prefixos `a[0..i)` e `b[0..j)`. A partir dela reconstruímos o diff
/// percorrendo a tabela de trás para frente, de forma iterativa.
library;

import 'dart:math' show max;

/// Tipo de cada linha exibida no diff.
enum TipoOperacao { igual, adicionada, removida }

/// Uma linha do diff: se ela é mantida, adicionada ou removida, e seu texto.
class LinhaDiff {
  final TipoOperacao tipo;
  final String texto;

  const LinhaDiff(this.tipo, this.texto);

  /// Símbolo de exibição: ' ' (igual), '+' (adicionada) ou '-' (removida).
  String get simbolo => switch (tipo) {
    TipoOperacao.igual => ' ',
    TipoOperacao.adicionada => '+',
    TipoOperacao.removida => '-',
  };

  /// Texto formatado para o terminal, por exemplo "+ taxa = 0.15".
  String formatar() => '$simbolo $texto';
}

/// Resultado completo da comparação entre duas versões.
class ResultadoDiff {
  /// Tabela de PD da LCS, com dimensões (n+1) x (m+1).
  final List<List<int>> tabela;

  /// Linhas do diff, na ordem em que devem ser exibidas.
  final List<LinhaDiff> linhas;

  const ResultadoDiff(this.tabela, this.linhas);

  /// Tamanho da LCS: é o valor da última célula da tabela.
  int get tamanhoLcs => tabela.last.last;

  /// As linhas em comum entre as duas versões, na ordem em que aparecem.
  List<String> get lcs => [
    for (final linha in linhas)
      if (linha.tipo == TipoOperacao.igual) linha.texto,
  ];

  /// Quantidade de linhas adicionadas.
  int get adicoes =>
      linhas.where((l) => l.tipo == TipoOperacao.adicionada).length;

  /// Quantidade de linhas removidas.
  int get remocoes =>
      linhas.where((l) => l.tipo == TipoOperacao.removida).length;
}

/// Constrói a tabela de PD da LCS entre [a] e [b].
///
/// Recorrência (sendo `T[i][j]` o tamanho da LCS de `a[0..i)` e `b[0..j)`):
///
///   T[0][j] = 0 e T[i][0] = 0 (prefixo vazio não tem nada em comum)
///   T[i][j] = T[i-1][j-1] + 1          se a[i-1] == b[j-1]
///   T[i][j] = max(T[i-1][j], T[i][j-1]) caso contrário
///
/// Preenchemos linha a linha, a partir dos casos base (iterativo, bottom-up),
/// então cada célula só usa valores já calculados. A alternativa top-down
/// seria a memoização recursiva, que aqui não é necessária.
///
/// Custo: tempo O(n·m) (uma comparação por célula) e memória O(n·m) para
/// guardar a tabela inteira, necessária para reconstruir o diff.
List<List<int>> construirTabelaLcs(List<String> a, List<String> b) {
  final n = a.length;
  final m = b.length;
  final tabela = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));

  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      if (a[i - 1] == b[j - 1]) {
        tabela[i][j] = tabela[i - 1][j - 1] + 1;
      } else {
        tabela[i][j] = max(tabela[i - 1][j], tabela[i][j - 1]);
      }
    }
  }
  return tabela;
}

/// Calcula o diff entre [versaoA] (antiga) e [versaoB] (nova).
///
/// A reconstrução parte de `(n, m)` e anda até `(0, 0)`, de forma iterativa
/// (sem recursão, para não estourar a pilha em arquivos grandes):
///
/// - linhas iguais: são parte da LCS, então saem como `igual` e voltamos
///   na diagonal;
/// - linhas diferentes: andamos para o lado de maior valor na tabela. Em
///   empate, removemos a linha de A.
///
/// A reconstrução gera as linhas de trás para frente, então invertemos a
/// lista no final. Depois, em cada trecho de linhas alteradas (sem `igual`
/// no meio), `_ordenarBlocos` alinha remoções e adições para definir a ordem
/// de exibição. A LCS define o que mudou; o alinhamento só define a ordem.
ResultadoDiff calcularDiff(List<String> versaoA, List<String> versaoB) {
  final tabela = construirTabelaLcs(versaoA, versaoB);

  final dasUltimas = <LinhaDiff>[];
  var i = versaoA.length;
  var j = versaoB.length;

  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && versaoA[i - 1] == versaoB[j - 1]) {
      dasUltimas.add(LinhaDiff(TipoOperacao.igual, versaoA[i - 1]));
      i--;
      j--;
    } else if (j == 0 || (i > 0 && tabela[i - 1][j] >= tabela[i][j - 1])) {
      dasUltimas.add(LinhaDiff(TipoOperacao.removida, versaoA[i - 1]));
      i--;
    } else {
      dasUltimas.add(LinhaDiff(TipoOperacao.adicionada, versaoB[j - 1]));
      j--;
    }
  }

  final ordenadas = dasUltimas.reversed.toList();
  return ResultadoDiff(tabela, _ordenarBlocos(ordenadas));
}

/// Limiar mínimo de similaridade para casar uma remoção com uma adição.
const _limiarSimilaridade = 0.5;

/// Limite de pares (remoção, adição) avaliados no alinhamento de um bloco.
/// Acima disso, o alinhamento é pulado (ver [_alinharBloco]).
const _limitePares = 10000;

/// Similaridade entre duas linhas, em [0, 1]: 2 * LCS_caracteres / (len a + len b).
///
/// Os "caracteres" são code points (`runes`), para que emojis e outros
/// caracteres fora do BMP contem como um só.
///
/// Custo: tempo O(La * Lb); memória O(min(La, Lb)), pois a LCS é calculada
/// mantendo só duas linhas da tabela.
///
/// Vale 1.0 para linhas idênticas e 0.0 quando não há nenhum caractere em comum.
/// Duas linhas vazias são consideradas idênticas.
double similaridadeLinhas(String a, String b) {
  final ra = a.runes.toList();
  final rb = b.runes.toList();
  final total = ra.length + rb.length;
  if (total == 0) return 1.0;
  return 2 * _lcsDeSequencias(ra, rb) / total;
}

/// Tamanho da LCS de duas sequências de code points, com memória O(min).
///
/// Mesma recorrência de [construirTabelaLcs], mas guardando só a linha
/// anterior e a atual, e a sequência mais curta como eixo das colunas.
int _lcsDeSequencias(List<int> a, List<int> b) {
  final curta = a.length <= b.length ? a : b;
  final longa = identical(curta, a) ? b : a;

  var anterior = List<int>.filled(curta.length + 1, 0);
  var atual = List<int>.filled(curta.length + 1, 0);

  for (final c in longa) {
    for (var j = 1; j <= curta.length; j++) {
      if (c == curta[j - 1]) {
        atual[j] = anterior[j - 1] + 1;
      } else {
        atual[j] = max(anterior[j], atual[j - 1]);
      }
    }
    final troca = anterior;
    anterior = atual;
    atual = troca;
  }
  return anterior[curta.length];
}

/// Dentro de cada trecho contíguo de linhas alteradas (sem 'igual' no meio),
/// decide a ORDEM de exibição das remoções e adições.
///
/// Importante: a LCS de linhas define O QUE mudou (o núcleo exigido). Este
/// passo só define a ORDEM de exibição dentro do bloco. A escolha de parear
/// linhas modificadas lado a lado é um critério deste trabalho, para mostrar
/// a alteração de cada linha junto da sua versão nova.
List<LinhaDiff> _ordenarBlocos(List<LinhaDiff> ordenadas) {
  final saida = <LinhaDiff>[];
  var k = 0;
  while (k < ordenadas.length) {
    if (ordenadas[k].tipo == TipoOperacao.igual) {
      saida.add(ordenadas[k]);
      k++;
      continue;
    }
    var fim = k;
    while (fim < ordenadas.length &&
        ordenadas[fim].tipo != TipoOperacao.igual) {
      fim++;
    }
    final bloco = ordenadas.sublist(k, fim);
    final removidas = [
      for (final l in bloco)
        if (l.tipo == TipoOperacao.removida) l.texto,
    ];
    final adicionadas = [
      for (final l in bloco)
        if (l.tipo == TipoOperacao.adicionada) l.texto,
    ];
    saida.addAll(_alinharBloco(removidas, adicionadas));
    k = fim;
  }
  return saida;
}

/// Alinha por Programação Dinâmica (estilo Needleman-Wunsch) as remoções
/// [removidas] com as adições [adicionadas] de um mesmo bloco.
///
/// Recorrência (sendo `B[i][j]` a soma máxima de similaridades usando
/// `removidas[0..i)` e `adicionadas[0..j)`):
///
///   B[i][j] = max(B[i-1][j], B[i][j-1])
///   e, se similaridade(r[i-1], d[j-1]) >= 0.5,
///   B[i][j] = max(..., B[i-1][j-1] + similaridade(r[i-1], d[j-1]))
///
/// Em empate, preferimos não casar. Um par casado sai como '-' seguido de '+';
/// remoções e adições soltas entre dois pares saem com as remoções primeiro.
///
/// Custo: tempo O(R·D·L²) no pior caso, em que R e D são os tamanhos das
/// listas e L o tamanho típico de uma linha (cada par usa `similaridadeLinhas`);
/// memória O(R·D) para a tabela de somas.
///
/// Limite: se R·D passar de [_limitePares], o alinhamento é pulado e saem
/// todas as remoções antes das adições. A LCS não muda, só a ordem de exibição.
List<LinhaDiff> _alinharBloco(List<String> removidas, List<String> adicionadas) {
  final n = removidas.length;
  final m = adicionadas.length;
  if (n * m > _limitePares) {
    return [
      for (final t in removidas) LinhaDiff(TipoOperacao.removida, t),
      for (final t in adicionadas) LinhaDiff(TipoOperacao.adicionada, t),
    ];
  }
  final melhor = List.generate(n + 1, (_) => List<double>.filled(m + 1, 0));

  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      var valor = max(melhor[i - 1][j], melhor[i][j - 1]);
      final similaridade = similaridadeLinhas(removidas[i - 1], adicionadas[j - 1]);
      if (similaridade >= _limiarSimilaridade) {
        valor = max(valor, melhor[i - 1][j - 1] + similaridade);
      }
      melhor[i][j] = valor;
    }
  }

  // Reconstrução de trás para frente. Cada passo é um par casado
  // (remoção, adição), uma remoção solta (adição null) ou uma adição solta.
  final passos = <(String?, String?)>[];
  var i = n;
  var j = m;
  while (i > 0 || j > 0) {
    if (i > 0 && melhor[i][j] == melhor[i - 1][j]) {
      passos.add((removidas[i - 1], null));
      i--;
    } else if (j > 0 && melhor[i][j] == melhor[i][j - 1]) {
      passos.add((null, adicionadas[j - 1]));
      j--;
    } else {
      passos.add((removidas[i - 1], adicionadas[j - 1]));
      i--;
      j--;
    }
  }

  final saida = <LinhaDiff>[];
  final removidasSoltas = <String>[];
  final adicionadasSoltas = <String>[];

  void descarregarSoltas() {
    saida
      ..addAll(removidasSoltas.map((t) => LinhaDiff(TipoOperacao.removida, t)))
      ..addAll(adicionadasSoltas.map((t) => LinhaDiff(TipoOperacao.adicionada, t)));
    removidasSoltas.clear();
    adicionadasSoltas.clear();
  }

  for (final (remocao, adicao) in passos.reversed) {
    if (remocao != null && adicao != null) {
      descarregarSoltas();
      saida
        ..add(LinhaDiff(TipoOperacao.removida, remocao))
        ..add(LinhaDiff(TipoOperacao.adicionada, adicao));
    } else if (remocao != null) {
      removidasSoltas.add(remocao);
    } else {
      adicionadasSoltas.add(adicao!);
    }
  }
  descarregarSoltas();
  return saida;
}

/// Renderiza a tabela de PD para exibição no terminal.
///
/// As linhas da tabela correspondem às linhas de [a] e as colunas às de [b].
/// Os textos longos são truncados para a tabela caber na tela.
String formatarTabela(ResultadoDiff r, List<String> a, List<String> b) {
  const larguraRotulo = 24;
  const larguraCelula = 4;

  String curto(String texto) {
    final t = texto.trim();
    return t.length <= 18 ? t : '${t.substring(0, 15)}...';
  }

  final buffer = StringBuffer();

  // Cabeçalho com os índices de B (colunas).
  buffer.write(' ' * larguraRotulo);
  for (var j = 0; j <= b.length; j++) {
    buffer.write('$j'.padLeft(larguraCelula));
  }
  buffer.writeln();

  // Uma linha da tabela para cada prefixo de A.
  for (var i = 0; i <= a.length; i++) {
    final rotulo = i == 0 ? '0 (início)' : '$i ${curto(a[i - 1])}';
    buffer.write(rotulo.padRight(larguraRotulo));
    for (final valor in r.tabela[i]) {
      buffer.write('$valor'.padLeft(larguraCelula));
    }
    buffer.writeln();
  }
  return buffer.toString();
}

/// Divide o conteúdo de um arquivo em linhas.
///
/// - Quebras '\n' separam as linhas; um '\r' final (CRLF do Windows) é removido.
/// - Se o conteúdo termina com quebra, a última "linha vazia" gerada pelo
///   split não conta como linha.
/// - Espaços e indentação são preservados, pois as linhas são comparadas
///   exatamente.
List<String> lerLinhas(String conteudo) {
  if (conteudo.isEmpty) return [];

  final partes = conteudo.split('\n');
  if (partes.last.isEmpty) partes.removeLast();

  return [
    for (final linha in partes)
      linha.endsWith('\r') ? linha.substring(0, linha.length - 1) : linha,
  ];
}
